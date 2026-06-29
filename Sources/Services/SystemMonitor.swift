import Foundation

/// 系统监控器 — 通过终端命令采集 CPU / 内存 / 进程信息
final class SystemMonitor {

    // MARK: - 公开 API

    /// 采集一份系统快照
    func takeSnapshot() async throws -> SystemSnapshot {
        let cpu   = try await measureCPU()
        let mem   = try await measureMemory()
        let procs = try await topProcesses()
        let load  = await loadAverage()

        return SystemSnapshot(
            timestamp: Date(),
            cpuUsage: cpu,
            memoryUsed: mem.used,
            memoryTotal: mem.total,
            memoryPressure: mem.pressure,
            loadAverage: load,
            processes: procs
        )
    }

    // MARK: - CPU

    /// 通过 `top -l 2 -s 1 -n 0` 取两次采样, 使用第二次结果（第一次不准）
    private func measureCPU() async throws -> Double {
        let raw = try await runAsync("/usr/bin/top", args: ["-l", "2", "-s", "1", "-n", "0"])
        let lines = raw.components(separatedBy: "\n")

        // 取最后一个 "CPU usage:" 行
        for line in lines.reversed() {
            if line.hasPrefix("CPU usage:") {
                return parseCpuLine(line) ?? 0
            }
        }
        return 0
    }

    /// 解析 "CPU usage: 5.26% user, 12.12% sys, 82.61% idle"
    private func parseCpuLine(_ line: String) -> Double? {
        let parts = line.components(separatedBy: ",")
        var user = 0.0, sys = 0.0
        for p in parts {
            let t = p.trimmingCharacters(in: .whitespaces)
            if t.contains("user"), let v = leadingDouble(t) { user = v }
            if t.contains("sys"),  let v = leadingDouble(t) { sys  = v }
        }
        return user + sys
    }

    // MARK: - 内存

    private func measureMemory() async throws -> (used: UInt64, total: UInt64, pressure: Double) {
        // 总物理内存
        let total = physicalMemory()

        // vm_stat 获取页统计
        let vmRaw = try await runAsync("/usr/bin/vm_stat", args: [])
        let pageSize = vmPageSize(from: vmRaw)

        // 解析每一行 "Key: value." — 注意 vm_stat 的键大小写不一(如 "Anonymous pages"、
        // "File-backed pages" 都是小写 p), 不能只筛 "Pages", 否则会漏掉关键字段。
        var pages: [String: UInt64] = [:]
        for line in vmRaw.components(separatedBy: "\n") {
            let kv = line.components(separatedBy: ":")
            guard kv.count == 2 else { continue }
            let key = kv[0].trimmingCharacters(in: .whitespaces)
            let val = kv[1].trimmingCharacters(in: .whitespaces)
                .trimmingCharacters(in: CharacterSet(charactersIn: "."))
            if let n = UInt64(val) { pages[key] = n }
        }

        let anonymous = pages["Anonymous pages"]              ?? 0  // 真·应用内存(不可直接回收)
        let wired     = pages["Pages wired down"]             ?? 0  // 内核常驻
        let comp      = pages["Pages occupied by compressor"] ?? 0  // 压缩内存

        // macOS 内存核算(对齐"活动监视器"的"已用内存"直觉):
        // 已用 = anonymous + wired + compressed。
        // 关键: 绝不能把 file-backed / inactive / speculative 这些可回收的文件缓存算作已用,
        // 否则在大内存机器上会把几十 GB 的磁盘缓存误报成"内存占用极高"。
        let totalPages = total / pageSize
        let usedPages  = anonymous + wired + comp
        let used = usedPages * pageSize

        var pressure = 0.0
        if totalPages > 0 {
            pressure = min(100, Double(usedPages) / Double(totalPages) * 100)
        }

        return (used, total, pressure)
    }

    /// 从 vm_stat 头部 "(page size of 16384 bytes)" 解析页大小, 解析失败回退 16384
    private func vmPageSize(from raw: String) -> UInt64 {
        if let line = raw.components(separatedBy: "\n").first,
           let range = line.range(of: "page size of "),
           let value = line[range.upperBound...].split(separator: " ").first,
           let n = UInt64(value) {
            return n
        }
        return 16384
    }

    private func physicalMemory() -> UInt64 {
        var size = 0
        sysctlbyname("hw.memsize", nil, &size, nil, 0)
        var mem = UInt64(0)
        sysctlbyname("hw.memsize", &mem, &size, nil, 0)
        return mem
    }

    // MARK: - 进程

    /// 获取 Top 50 进程 (按 CPU 排序)
    private func topProcesses() async throws -> [ProcessInfo] {
        let raw = try await runAsync("/bin/ps", args: ["aux", "-r"])
        let lines = raw.components(separatedBy: "\n").dropFirst() // 跳过表头

        var result: [ProcessInfo] = []
        for line in lines.prefix(50) {
            guard let p = parseProcessLine(line) else { continue }
            result.append(p)
        }
        return result
    }

    /// 解析 ps aux 的一行输出
    /// USER PID %CPU %MEM VSZ RSS TT STAT STARTED TIME COMMAND...
    private func parseProcessLine(_ line: String) -> ProcessInfo? {
        let comps = line.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
        guard comps.count >= 11 else { return nil }

        let pid  = Int(comps[1]) ?? 0
        let cpu  = Double(comps[2]) ?? 0
        let mem  = Double(comps[3]) ?? 0
        let name = (comps[10] as NSString).lastPathComponent
        let cmd  = comps[10...].joined(separator: " ")

        return ProcessInfo(id: pid, name: name, command: cmd, cpu: cpu, memory: mem)
    }

    // MARK: - 负载

    private func loadAverage() async -> [Double] {
        let raw = (try? await runAsync("/usr/sbin/sysctl", args: ["-n", "vm.loadavg"])) ?? ""
        let parts = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: .whitespaces)
            .compactMap { Double($0) }
        return parts.isEmpty ? [0, 0, 0] : parts
    }

    // MARK: - 工具

    /// 异步执行外部命令并返回 stdout (不阻塞协作线程池)
    ///
    /// 注意: 必须在 `run()` 之后、`waitUntilExit()` 之前持续读取管道。
    /// 像 `ps aux` 这类命令输出可达数百 KB, 远超管道 64KB 缓冲区;
    /// 若等到 terminationHandler 里才读, 子进程会因写满缓冲区而阻塞、永不退出, 造成死锁。
    @discardableResult
    private func runAsync(_ path: String, args: [String]) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            // 放到全局队列, 避免 readDataToEndOfFile 的阻塞读占用协作线程池
            DispatchQueue.global(qos: .userInitiated).async {
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: path)
                proc.arguments = args

                let pipe = Pipe()
                proc.standardOutput = pipe
                proc.standardError = pipe

                do {
                    try proc.run()
                } catch {
                    continuation.resume(throwing: error)
                    return
                }

                // 边产出边消费: readDataToEndOfFile 会一直读到子进程关闭管道(退出)为止
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                proc.waitUntilExit()

                let result = String(data: data, encoding: .utf8) ?? ""
                continuation.resume(returning: result)
            }
        }
    }

    /// 从字符串开头提取 Double
    private func leadingDouble(_ s: String) -> Double? {
        var num = ""
        for ch in s {
            if ch.isNumber || ch == "." { num.append(ch) }
            else if !num.isEmpty { break }
        }
        return Double(num)
    }
}
