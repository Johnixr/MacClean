import Foundation

/// AI 分析服务 — 调用 OpenAI 兼容 API 分析系统快照
final class AIService {

    /// 对系统快照进行 AI 分析
    func analyze(snapshot: SystemSnapshot, config: AppConfig) async throws -> AnalysisResult {
        guard !config.apiKey.isEmpty else {
            throw AIError.noAPIKey
        }

        let url = URL(string: config.apiBaseURL)!

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(config.apiKey)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 60

        let body = buildRequestBody(snapshot: snapshot, config: config)
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw AIError.invalidResponse
        }
        guard http.statusCode == 200 else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw AIError.httpError(http.statusCode, body)
        }

        return try parseResponse(data: data)
    }

    // MARK: - 构建请求

    private func buildRequestBody(snapshot: SystemSnapshot, config: AppConfig) -> [String: Any] {
        let systemPrompt = """
        你是一个 macOS 系统资源分析专家。用户会给你一份系统快照数据，你需要：

        1. 分析 CPU 和内存的使用情况
        2. 识别占用资源过多或行为异常的进程
        3. 给出分级建议（哪些可以安全终止、哪些需要观察）

        风险评估规则：
        - high: CPU > 50% 或内存 > 10% 且非系统关键进程
        - medium: CPU 10-50% 或内存 5-10% 且非必要进程
        - low: 略高于正常水平但尚不确定

        可信度评估规则：
        - high: 明确是僵尸进程、崩溃残留、已知问题进程（如卡住的 Chrome 渲染器）
        - medium: 可能是问题进程但无法完全确认
        - low: 信息不足, 仅基于数值推断

        绝对不要建议终止以下系统关键进程：
        kernel_task, launchd, WindowServer, SystemUIServer, Dock, Finder, \
        loginwindow, cfprefsd, diskarbitrationd, configd, notifyd, opendirectoryd

        你必须以纯 JSON 格式回复, 不要包含 markdown 代码块标记, 格式如下：
        {
          "summary": "一句话总结当前系统状况",
          "overallRisk": "high/medium/low",
          "processes": [
            {
              "pid": 1234,
              "name": "进程名",
              "command": "完整命令",
              "cpu": 45.2,
              "memory": 12.3,
              "riskLevel": "high/medium/low",
              "confidence": "high/medium/low",
              "reason": "为什么建议处理这个进程",
              "action": "kill/monitor"
            }
          ]
        }

        如果没有需要关注的进程, processes 数组可以为空, 但 summary 里要说明系统运行正常。
        """

        let userPrompt = buildUserPrompt(snapshot: snapshot)

        return [
            "model": config.model,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user",   "content": userPrompt]
            ],
            "temperature": 0.3,
            "max_tokens": 2000
        ]
    }

    private func buildUserPrompt(snapshot: SystemSnapshot) -> String {
        var parts: [String] = []

        parts.append("=== 系统快照 ===")
        parts.append(String(format: "CPU 使用率: %.1f%%", snapshot.cpuUsage))
        parts.append("内存: \(snapshot.memoryUsedFormatted) / \(snapshot.memoryTotalFormatted)")
        parts.append(String(format: "内存压力: %.1f%%", snapshot.memoryPressure))

        if !snapshot.loadAverage.isEmpty {
            let load = snapshot.loadAverage.map { String(format: "%.2f", $0) }.joined(separator: ", ")
            parts.append("负载均值 (1/5/15min): \(load)")
        }

        parts.append("")
        parts.append("=== Top 进程 (按 CPU 排序) ===")
        // 注意: 不要用 String(format:) 的 %s/%@ 拼 Swift 字符串, 会触发 strlen 越界崩溃。
        // 这里用纯 Swift 插值, 字段以 | 分隔, 对 LLM 解析足够清晰。
        parts.append("PID | 名称 | CPU% | MEM% | 命令")
        parts.append(String(repeating: "-", count: 60))

        for p in snapshot.processes.prefix(30) {
            let cpu = String(format: "%.1f", p.cpu)
            let mem = String(format: "%.1f", p.memory)
            parts.append("\(p.id) | \(p.name.prefix(24)) | \(cpu)% | \(mem)% | \(p.command)")
        }

        parts.append("")
        parts.append("请分析以上数据, 以 JSON 格式返回你的分析结果。")

        return parts.joined(separator: "\n")
    }

    // MARK: - 解析响应

    private func parseResponse(data: Data) throws -> AnalysisResult {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let first = choices.first,
              let message = first["message"] as? [String: Any],
              let content = message["content"] as? String else {
            throw AIError.parseFailed("无法解析 API 响应")
        }

        // 尝试清理可能的 markdown 代码块包裹
        var cleaned = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("```") {
            // 去掉开头的 ```json 或 ```
            if let idx = cleaned.firstIndex(of: "\n") {
                cleaned = String(cleaned[cleaned.index(after: idx)...])
            }
            if cleaned.hasSuffix("```") {
                cleaned = String(cleaned.dropLast(3))
            }
            cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        guard let resultData = cleaned.data(using: .utf8),
              let resultJSON = try JSONSerialization.jsonObject(with: resultData) as? [String: Any] else {
            throw AIError.parseFailed("AI 返回的内容不是有效 JSON:\n\(content)")
        }

        let summary     = resultJSON["summary"] as? String ?? "分析完成"
        let overallRisk = resultJSON["overallRisk"] as? String ?? "low"

        var recommendations: [ProcessRecommendation] = []
        if let procs = resultJSON["processes"] as? [[String: Any]] {
            for p in procs {
                let rec = ProcessRecommendation(
                    id: p["pid"] as? Int ?? 0,
                    name: p["name"] as? String ?? "",
                    command: p["command"] as? String ?? "",
                    cpu: p["cpu"] as? Double ?? 0,
                    memory: p["memory"] as? Double ?? 0,
                    riskLevel: p["riskLevel"] as? String ?? "low",
                    confidence: p["confidence"] as? String ?? "low",
                    reason: p["reason"] as? String ?? "",
                    action: p["action"] as? String ?? "monitor"
                )
                recommendations.append(rec)
            }
        }

        return AnalysisResult(
            summary: summary,
            overallRisk: overallRisk,
            processes: recommendations
        )
    }

    // MARK: - 错误

    enum AIError: LocalizedError {
        case noAPIKey
        case invalidResponse
        case httpError(Int, String)
        case parseFailed(String)

        var errorDescription: String? {
            switch self {
            case .noAPIKey:
                return "未配置 API Key, 请在设置中填入或创建 .local-secrets.json"
            case .invalidResponse:
                return "无效的 API 响应"
            case .httpError(let code, let body):
                return "API 请求失败 (HTTP \(code)): \(body.prefix(200))"
            case .parseFailed(let msg):
                return "解析失败: \(msg)"
            }
        }
    }
}
