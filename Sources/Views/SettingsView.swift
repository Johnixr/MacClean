import SwiftUI

/// 设置窗口
struct SettingsView: View {
    @ObservedObject var viewModel: AppViewModel

    @State private var apiBaseURL: String = ""
    @State private var apiKey: String = ""
    @State private var model: String = ""
    @State private var cpuThreshold: String = ""
    @State private var memoryThreshold: String = ""
    @State private var changeThreshold: String = ""
    @State private var checkInterval: String = ""
    @State private var showSaveConfirm = false

    var body: some View {
        VStack(spacing: 0) {
            // 标题栏
            HStack(spacing: 8) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(.blue)
                Text("MacClean 设置")
                    .font(.system(size: 15, weight: .bold))
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)

            Divider().opacity(0.5)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    apiSection
                    thresholdSection
                    intervalSection
                }
                .padding(20)
            }

            Divider().opacity(0.5)

            // 底部操作栏
            HStack {
                Button {
                    viewModel.resetConfig()
                    loadFromConfig()
                } label: {
                    Text("恢复默认")
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)

                Spacer()

                if showSaveConfirm {
                    HStack(spacing: 3) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(.green)
                        Text("已保存")
                            .font(.system(size: 10))
                            .foregroundStyle(.green)
                    }
                    .transition(.opacity)
                }

                Button {
                    NSApp.keyWindow?.performClose(nil)
                } label: {
                    Text("取消")
                        .font(.system(size: 11))
                }
                .buttonStyle(.bordered)

                Button {
                    saveConfig()
                    withAnimation { showSaveConfirm = true }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        withAnimation { showSaveConfirm = false }
                    }
                } label: {
                    Text("保存")
                        .font(.system(size: 11, weight: .medium))
                        .frame(minWidth: 50)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .frame(width: 480, height: 620)
        .onAppear { loadFromConfig() }
    }

    // MARK: - API 设置

    private var apiSection: some View {
        card {
            sectionHeader(icon: "network", title: "AI 接口配置")

            fieldRow(label: "API Base URL", text: $apiBaseURL,
                     placeholder: "https://api.openai.com/v1/chat/completions")

            fieldRow(label: "API Key", text: $apiKey,
                     placeholder: "sk-...", isSecure: true)

            fieldRow(label: "模型名称", text: $model,
                     placeholder: "gpt-4o-mini")
        }
    }

    // MARK: - 阈值设置

    private var thresholdSection: some View {
        card {
            sectionHeader(icon: "gauge.with.dots.needle.67percent", title: "监控阈值")

            HStack(spacing: 12) {
                thresholdField(label: "CPU (%)", text: $cpuThreshold)
                thresholdField(label: "内存压力 (%)", text: $memoryThreshold)
                thresholdField(label: "变化幅度 (%)", text: $changeThreshold)
            }

            Text("超过阈值或短时间内变化幅度超过设定值时, 将自动触发 AI 深度分析")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - 采样间隔

    private var intervalSection: some View {
        card {
            sectionHeader(icon: "timer", title: "采样间隔")

            HStack(spacing: 6) {
                TextField("60", text: $checkInterval)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 70)
                    .font(.system(size: 12, design: .monospaced))
                Text("秒")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
            }

            Text("建议 30–300 秒。间隔越短检测越灵敏, 但资源消耗越高")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - 辅助视图

    /// 卡片容器: 统一内边距、背景与圆角
    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10, content: content)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.secondary.opacity(0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.secondary.opacity(0.12), lineWidth: 0.5)
            )
    }

    private func sectionHeader(icon: String, title: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.blue)
            Text(title)
                .font(.system(size: 12, weight: .bold))
            Spacer()
        }
        .padding(.bottom, 2)
    }

    private func fieldRow(label: String, text: Binding<String>, placeholder: String, isSecure: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
            Group {
                if isSecure {
                    SecureField(placeholder, text: text)
                } else {
                    TextField(placeholder, text: text)
                }
            }
            .textFieldStyle(.roundedBorder)
            .font(.system(size: 12))
        }
    }

    private func thresholdField(label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
            TextField("0", text: text)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12, design: .monospaced))
                .frame(maxWidth: 90)
        }
    }

    // MARK: - 数据绑定

    private func loadFromConfig() {
        let c = viewModel.config
        apiBaseURL = c.apiBaseURL
        apiKey = c.apiKey
        model = c.model
        cpuThreshold = String(format: "%.0f", c.cpuThreshold)
        memoryThreshold = String(format: "%.0f", c.memoryThreshold)
        changeThreshold = String(format: "%.0f", c.changeThreshold)
        checkInterval = String(format: "%.0f", c.checkInterval)
    }

    private func saveConfig() {
        var c = viewModel.config
        c.apiBaseURL = apiBaseURL.isEmpty ? AppConfig.default.apiBaseURL : apiBaseURL
        c.apiKey = apiKey.isEmpty ? AppConfig.default.apiKey : apiKey
        c.model = model.isEmpty ? AppConfig.default.model : model
        c.cpuThreshold = Double(cpuThreshold) ?? AppConfig.default.cpuThreshold
        c.memoryThreshold = Double(memoryThreshold) ?? AppConfig.default.memoryThreshold
        c.changeThreshold = Double(changeThreshold) ?? AppConfig.default.changeThreshold
        c.checkInterval = max(10, Double(checkInterval) ?? AppConfig.default.checkInterval)
        viewModel.updateConfig(c)
    }
}
