import Foundation

/// 应用配置 — 持久化到 ~/Library/Application Support/MacClean/config.json
struct AppConfig: Codable {
    // API 设置
    var apiBaseURL: String
    var apiKey: String
    var model: String

    // 监控阈值
    var cpuThreshold: Double           // CPU 使用率阈值 (%)
    var memoryThreshold: Double        // 内存压力阈值 (%)
    var changeThreshold: Double        // 变化幅度阈值 (%)

    // 采样间隔
    var checkInterval: TimeInterval    // 秒

    /// 默认配置 (不含 API Key, 用户需自行配置)
    static let `default` = AppConfig(
        apiBaseURL: "https://open.bigmodel.cn/api/paas/v4/chat/completions",
        apiKey: "",
        model: "glm-4-flash",
        cpuThreshold: 70,
        memoryThreshold: 75,
        changeThreshold: 25,
        checkInterval: 60
    )
}

/// 本地密钥配置 (仅存在于 .local-secrets.json, 不提交到 Git)
struct LocalSecrets: Codable {
    var apiBaseURL: String?
    var apiKey: String?
    var model: String?
}

/// 配置管理器
final class ConfigManager {
    static let shared = ConfigManager()

    private let fileManager = FileManager.default
    private var configURL: URL {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let appDir = appSupport.appendingPathComponent("MacClean", isDirectory: true)
        try? fileManager.createDirectory(at: appDir, withIntermediateDirectories: true)
        return appDir.appendingPathComponent("config.json")
    }

    private var _config: AppConfig?

    var config: AppConfig {
        get {
            if let c = _config { return c }
            let loaded = load()
            _config = loaded
            return loaded
        }
        set {
            _config = newValue
            save(newValue)
        }
    }

    // MARK: - 持久化

    private func load() -> AppConfig {
        // 1. 加载持久化配置 (或默认值)
        var cfg: AppConfig
        if fileManager.fileExists(atPath: configURL.path),
           let data = try? Data(contentsOf: configURL),
           let decoded = try? JSONDecoder().decode(AppConfig.self, from: data) {
            cfg = decoded
        } else {
            cfg = AppConfig.default
        }

        // 2. 叠加本地密钥 (开发阶段, 不提交到 Git)
        if let secrets = loadLocalSecrets() {
            if let key = secrets.apiKey, !key.isEmpty { cfg.apiKey = key }
            if let url = secrets.apiBaseURL, !url.isEmpty { cfg.apiBaseURL = url }
            if let model = secrets.model, !model.isEmpty { cfg.model = model }
        }

        // 3. 首次运行: 写入默认配置
        if !fileManager.fileExists(atPath: configURL.path) {
            save(cfg)
        }

        return cfg
    }

    private func save(_ config: AppConfig) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(config) {
            try? data.write(to: configURL, options: .atomic)
        }
    }

    // MARK: - 本地密钥

    /// 从 .local-secrets.json 加载密钥 (依次查找项目目录和 App Support 目录)
    private func loadLocalSecrets() -> LocalSecrets? {
        let candidates = localSecretsPaths()
        for path in candidates {
            if fileManager.fileExists(atPath: path),
               let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
               let secrets = try? JSONDecoder().decode(LocalSecrets.self, from: data) {
                return secrets
            }
        }
        return nil
    }

    private func localSecretsPaths() -> [String] {
        var paths: [String] = []

        // 项目根目录 (开发时)
        let projectDir = URL(fileURLWithPath: #file)
            .deletingLastPathComponent() // Services/
            .deletingLastPathComponent() // Sources/
            .deletingLastPathComponent() // 项目根目录
        paths.append(projectDir.appendingPathComponent(".local-secrets.json").path)

        // App Support 目录 (安装后)
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        paths.append(appSupport.appendingPathComponent("MacClean/.local-secrets.json").path)

        return paths
    }

    /// 重置为默认配置
    func resetToDefault() {
        config = .default
    }
}
