import Foundation

/// AI 分析结果
struct AnalysisResult: Codable {
    let summary: String
    let overallRisk: String
    let processes: [ProcessRecommendation]
    let timestamp: Date

    init(summary: String, overallRisk: String, processes: [ProcessRecommendation], timestamp: Date = Date()) {
        self.summary = summary
        self.overallRisk = overallRisk
        self.processes = processes
        self.timestamp = timestamp
    }
}

/// 单个进程的处理建议
struct ProcessRecommendation: Identifiable, Codable {
    let id: Int          // PID
    let name: String     // 进程名
    let command: String  // 完整命令
    let cpu: Double
    let memory: Double
    let riskLevel: String   // high / medium / low
    let confidence: String  // high / medium / low
    let reason: String      // 为什么建议 kill
    let action: String      // kill / monitor

    /// 综合可信度标签
    var trustLabel: String {
        let riskMap: [String: String] = ["high": "高风险", "medium": "中风险", "low": "低风险"]
        let confMap: [String: String] = ["high": "高可信", "medium": "中可信", "low": "低可信"]
        let r = riskMap[riskLevel] ?? riskLevel
        let c = confMap[confidence] ?? confidence
        return "\(r) · \(c)"
    }

    /// 操作标签
    var actionLabel: String {
        switch action {
        case "kill":    return "建议终止"
        case "monitor": return "建议观察"
        default:        return action
        }
    }
}
