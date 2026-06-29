import Foundation

/// 系统运行状态等级
enum SystemStatus: String, Codable {
    case normal    // 一切正常
    case warning   // 有警告但未达危险
    case critical  // 需要关注

    var label: String {
        switch self {
        case .normal:   return "正常"
        case .warning:  return "警告"
        case .critical: return "异常"
        }
    }

    /// SF Symbol 名称
    var iconName: String {
        switch self {
        case .normal:   return "checkmark.circle.fill"
        case .warning:  return "exclamationmark.triangle.fill"
        case .critical: return "xmark.octagon.fill"
        }
    }
}

/// 系统快照 — 某一刻的完整系统状态
struct SystemSnapshot {
    let timestamp: Date
    let cpuUsage: Double          // 整体 CPU 使用率 0–100
    let memoryUsed: UInt64        // 已用内存 (bytes)
    let memoryTotal: UInt64       // 总物理内存 (bytes)
    let memoryPressure: Double    // 内存压力 0–100
    let loadAverage: [Double]     // 1 / 5 / 15 分钟负载
    let processes: [ProcessInfo]  // 进程列表

    var memoryUsagePercent: Double {
        guard memoryTotal > 0 else { return 0 }
        return Double(memoryUsed) / Double(memoryTotal) * 100
    }

    var memoryUsedFormatted: String { formatBytes(memoryUsed) }
    var memoryTotalFormatted: String { formatBytes(memoryTotal) }

    private func formatBytes(_ bytes: UInt64) -> String {
        let gb = Double(bytes) / 1_073_741_824
        if gb >= 1 { return String(format: "%.1f GB", gb) }
        let mb = Double(bytes) / 1_048_576
        return String(format: "%.0f MB", mb)
    }
}

/// 单个进程的信息
struct ProcessInfo: Identifiable, Codable {
    let id: Int        // PID
    let name: String   // 进程名
    let command: String // 完整命令
    let cpu: Double    // CPU %
    let memory: Double // 内存 %

    var id_: Int { id }
}
