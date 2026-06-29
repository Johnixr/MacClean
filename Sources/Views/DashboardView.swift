import SwiftUI

/// 主面板视图
struct DashboardView: View {
    @ObservedObject var viewModel: AppViewModel

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.5)
            metricsSection
            Divider().opacity(0.5)
            contentSection
            Divider().opacity(0.5)
            footer
        }
        .frame(width: 360)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 6) {
            Image(systemName: "sparkles")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.blue)
            Text("MacClean")
                .font(.system(size: 13, weight: .bold))
            Spacer()
            if viewModel.isAnalyzing {
                ProgressView()
                    .controlSize(.mini)
                    .scaleEffect(0.7)
            }
            Text(timeString)
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.quaternary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    // MARK: - Metrics

    private var metricsSection: some View {
        Group {
            if let snap = viewModel.latestSnapshot {
                VStack(spacing: 4) {
                    HStack(spacing: 0) {
                        metricCell(
                            icon: "cpu.fill",
                            label: "CPU",
                            value: String(format: "%.0f%%", snap.cpuUsage),
                            color: snap.cpuUsage > viewModel.config.cpuThreshold ? .red : .blue
                        )
                        separator
                        metricCell(
                            icon: "memorychip.fill",
                            label: "内存",
                            value: snap.memoryUsedFormatted,
                            subValue: "/ \(snap.memoryTotalFormatted)",
                            color: snap.memoryPressure > viewModel.config.memoryThreshold ? .red : .blue
                        )
                        separator
                        metricCell(
                            icon: "gauge.with.dots.needle.67percent",
                            label: "压力",
                            value: String(format: "%.0f%%", snap.memoryPressure),
                            color: pressureColor(snap.memoryPressure)
                        )
                    }

                    if !snap.loadAverage.isEmpty {
                        HStack(spacing: 3) {
                            Text("Load")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(.quaternary)
                            Text(snap.loadAverage.map { String(format: "%.2f", $0) }.joined(separator: "  "))
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.bottom, 2)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
            } else {
                HStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.small)
                    Text("正在采集系统数据...")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
            }
        }
    }

    private var separator: some View {
        Rectangle()
            .fill(.quaternary)
            .frame(width: 0.5, height: 24)
    }

    private func metricCell(icon: String, label: String, value: String, subValue: String? = nil, color: Color) -> some View {
        VStack(spacing: 1) {
            HStack(spacing: 2) {
                Image(systemName: icon)
                    .font(.system(size: 7))
                    .foregroundStyle(color.opacity(0.7))
                Text(label)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(value)
                    .font(.system(size: 13, weight: .bold, design: .rounded).monospaced())
                    .foregroundStyle(color)
                if let sub = subValue {
                    Text(sub)
                        .font(.system(size: 8))
                        .foregroundStyle(.quaternary)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func pressureColor(_ pressure: Double) -> Color {
        let t = viewModel.config.memoryThreshold
        if pressure >= t { return .red }
        if pressure >= t * 0.8 { return .orange }
        return .blue
    }

    // MARK: - Content

    @ViewBuilder
    private var contentSection: some View {
        if viewModel.isAnalyzing {
            analyzingView
        } else if let error = viewModel.analysisError {
            errorView(error)
        } else if let result = viewModel.latestResult {
            resultView(result)
        } else {
            emptyView
        }
    }

    private var analyzingView: some View {
        HStack(spacing: 8) {
            Image(systemName: "brain.head.profile")
                .font(.system(size: 14))
                .foregroundStyle(.blue.opacity(0.8))
            VStack(alignment: .leading, spacing: 1) {
                Text("AI 正在深度分析...")
                    .font(.system(size: 12, weight: .medium))
                Text("调用模型分析系统状态")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 16)
    }

    private func errorView(_ error: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 13))
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("分析遇到问题")
                    .font(.system(size: 11, weight: .medium))
                Text(error)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private func resultView(_ result: AnalysisResult) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Circle()
                        .fill(riskColor(result.overallRisk))
                        .frame(width: 6, height: 6)
                    Text(result.summary)
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(2)
                }

                if result.processes.isEmpty {
                    Text("当前无需关注的进程")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(result.processes) { rec in
                        processRow(rec)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
        }
        .frame(maxHeight: 320)
    }

    private func processRow(_ rec: ProcessRecommendation) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Text(rec.trustLabel)
                    .font(.system(size: 8, weight: .bold))
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(riskColor(rec.riskLevel).opacity(0.12))
                    .foregroundStyle(riskColor(rec.riskLevel))
                    .clipShape(RoundedRectangle(cornerRadius: 3))

                Text(rec.actionLabel)
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(rec.action == "kill" ? .red : .orange)

                Spacer()

                Text(String(format: "CPU %.0f%%  MEM %.0f%%", rec.cpu, rec.memory))
                    .font(.system(size: 8, design: .monospaced))
                    .foregroundStyle(.quaternary)
            }

            HStack(spacing: 3) {
                Text(rec.name)
                    .font(.system(size: 11, weight: .semibold))
                Text("PID \(rec.id)")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(.quaternary)
            }

            Text(rec.reason)
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
                .lineLimit(2)

            if rec.action == "kill" {
                Button {
                    viewModel.killProcess(pid: rec.id)
                } label: {
                    Label("终止", systemImage: "xmark.circle.fill")
                        .font(.system(size: 9))
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .tint(.red)
            }
        }
        .padding(6)
        .background(.quaternary.opacity(0.2))
        .clipShape(RoundedRectangle(cornerRadius: 5))
    }

    private var emptyView: some View {
        VStack(spacing: 4) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 18))
                .foregroundStyle(.green)
            Text("系统运行正常")
                .font(.system(size: 12, weight: .medium))
            Text("暂未触发 AI 深度分析")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 8) {
            Button {
                viewModel.manualAnalyze()
            } label: {
                HStack(spacing: 5) {
                    if viewModel.isAnalyzing {
                        ProgressView()
                            .controlSize(.mini)
                            .scaleEffect(0.7)
                    } else {
                        Image(systemName: "wand.and.stars")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    Text(viewModel.isAnalyzing ? "分析中…" : "手动分析")
                        .font(.system(size: 12, weight: .semibold))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 28)
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)
            .disabled(viewModel.isAnalyzing)

            HoverIconButton(systemName: "gearshape.fill", help: "设置") {
                viewModel.openSettings()
            }

            HoverIconButton(systemName: "power", help: "退出 MacClean", role: .destructive) {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    // MARK: - Helpers

    private func riskColor(_ risk: String) -> Color {
        switch risk {
        case "high":   return .red
        case "medium": return .orange
        default:       return .green
        }
    }

    private var timeString: String {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm:ss"
        return fmt.string(from: Date())
    }
}

// MARK: - 悬停图标按钮

/// 方形图标按钮, 带悬停高亮; 用于设置/退出等次级操作
private struct HoverIconButton: View {
    let systemName: String
    let help: String
    var role: ButtonRole? = nil
    let action: () -> Void

    @State private var hovering = false

    private var tint: Color { role == .destructive ? .red : .secondary }

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(hovering ? (role == .destructive ? Color.red : .primary) : tint)
                .frame(width: 28, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(hovering ? tint.opacity(0.15) : Color.secondary.opacity(0.08))
                )
        }
        .buttonStyle(.plain)
        .help(help)
        .onHover { hovering = $0 }
    }
}
