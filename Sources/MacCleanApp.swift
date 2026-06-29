import AppKit
import SwiftUI
import Combine
import UserNotifications

// MARK: - AppDelegate: 直接操作 NSStatusBar

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var settingsWindow: NSWindow?
    private(set) var viewModel: AppViewModel!
    private var cancellables = Set<AnyCancellable>()

    // MARK: - App Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        setup()
    }

    // MARK: - Setup

    func setup() {
        // 1. 初始化 ViewModel
        viewModel = AppViewModel()
        viewModel.delegate = self

        // 2. 创建状态栏图标
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            updateIconButton(button, symbolName: "checkmark.circle.fill", tint: .systemGreen)
            button.action = #selector(togglePopover)
            button.target = self
        }

        // 3. 创建弹出面板
        popover = NSPopover()
        popover.contentSize = NSSize(width: 380, height: 600)
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(
            rootView: DashboardView(viewModel: viewModel)
        )

        // 4. 监听状态变化, 更新图标
        viewModel.$status
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                self?.updateIcon(for: status)
            }
            .store(in: &cancellables)

        FileHandle.standardError.write(Data("[MacClean] 初始化完成\n".utf8))
    }

    // MARK: - 图标

    private func updateIconButton(_ button: NSStatusBarButton, symbolName: String, tint: NSColor) {
        let config = NSImage.SymbolConfiguration(scale: .large)
        if let img = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)?
            .withSymbolConfiguration(config) {
            img.isTemplate = true
            button.image = img
            button.contentTintColor = tint
        }
    }

    private func updateIcon(for status: SystemStatus) {
        guard let button = statusItem.button else { return }
        switch status {
        case .normal:
            updateIconButton(button, symbolName: "checkmark.circle.fill", tint: .systemGreen)
        case .warning:
            updateIconButton(button, symbolName: "exclamationmark.triangle.fill", tint: .systemOrange)
        case .critical:
            updateIconButton(button, symbolName: "xmark.octagon.fill", tint: .systemRed)
        }
    }

    // MARK: - 弹出面板

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    // MARK: - 设置窗口

    func showSettingsWindow() {
        if let existing = settingsWindow, existing.isVisible {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 620),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "MacClean 设置"
        window.center()
        window.isReleasedWhenClosed = false
        window.contentViewController = NSHostingController(
            rootView: SettingsView(viewModel: viewModel)
        )
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow = window
    }
}

// MARK: - 核心 ViewModel

final class AppViewModel: ObservableObject {
    @Published var status: SystemStatus = .normal
    @Published var latestSnapshot: SystemSnapshot?
    @Published var latestResult: AnalysisResult?
    @Published var isAnalyzing = false
    @Published var analysisError: String?
    @Published var config: AppConfig

    weak var delegate: AppDelegate?

    private let monitor = SystemMonitor()
    private let ai = AIService()
    private let configManager = ConfigManager.shared
    private var snapshots: [SystemSnapshot] = []
    private let maxHistory = 10

    init() {
        self.config = configManager.config
        Task.detached(priority: .utility) { [weak self] in
            await self?.startMonitoring()
        }
    }

    // MARK: - 监控循环

    private func startMonitoring() async {
        await performCheck()

        while !Task.isCancelled {
            let interval = UInt64(config.checkInterval * 1_000_000_000)
            try? await Task.sleep(nanoseconds: interval)
            await performCheck()
        }
    }

    private func performCheck() async {
        do {
            let snapshot = try await monitor.takeSnapshot()
            await MainActor.run {
                self.latestSnapshot = snapshot
            }

            snapshots.append(snapshot)
            if snapshots.count > maxHistory { snapshots.removeFirst() }

            if shouldTriggerAI(snapshot: snapshot) {
                await triggerAnalysis(snapshot: snapshot)
            }
        } catch {
            FileHandle.standardError.write(
                Data("[MacClean] 采样失败: \(error.localizedDescription)\n".utf8))
        }
    }

    private func shouldTriggerAI(snapshot: SystemSnapshot) -> Bool {
        if snapshot.cpuUsage >= config.cpuThreshold { return true }
        if snapshot.memoryPressure >= config.memoryThreshold { return true }

        if let prev = snapshots.dropLast().last {
            let cpuDelta = abs(snapshot.cpuUsage - prev.cpuUsage)
            let memDelta = abs(snapshot.memoryPressure - prev.memoryPressure)
            if cpuDelta >= config.changeThreshold || memDelta >= config.changeThreshold {
                return true
            }
        }
        return false
    }

    private func triggerAnalysis(snapshot: SystemSnapshot) async {
        await MainActor.run {
            self.isAnalyzing = true
            self.analysisError = nil
        }

        do {
            let result = try await ai.analyze(snapshot: snapshot, config: config)
            await MainActor.run {
                self.latestResult = result
                switch result.overallRisk {
                case "high":   self.status = .critical
                case "medium": self.status = .warning
                default:       self.status = .normal
                }
                self.isAnalyzing = false
            }
            sendNotification(result: result)
        } catch {
            let msg = error.localizedDescription
            FileHandle.standardError.write(
                Data("[MacClean] AI 分析失败: \(msg)\n".utf8))
            await MainActor.run {
                self.analysisError = "AI 分析失败: \(msg)"
                self.isAnalyzing = false
            }
        }
    }

    // MARK: - 用户操作

    func manualAnalyze() {
        analysisError = nil
        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self = self else { return }
            if self.latestSnapshot == nil {
                do {
                    let snap = try await self.monitor.takeSnapshot()
                    await MainActor.run {
                        self.latestSnapshot = snap
                    }
                    self.snapshots.append(snap)
                    await self.triggerAnalysis(snapshot: snap)
                } catch {
                    let msg = error.localizedDescription
                    await MainActor.run {
                        self.analysisError = "采样失败: \(msg)"
                    }
                }
            } else {
                await self.triggerAnalysis(snapshot: self.latestSnapshot!)
            }
        }
    }

    func killProcess(pid: Int) {
        Task.detached {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/bin/kill")
            proc.arguments = ["-TERM", String(pid)]
            do {
                try proc.run()
                proc.waitUntilExit()
            } catch {
                FileHandle.standardError.write(
                    Data("[MacClean] 终止进程 \(pid) 失败: \(error.localizedDescription)\n".utf8))
            }
        }
    }

    func openSettings() {
        delegate?.showSettingsWindow()
    }

    func updateConfig(_ newConfig: AppConfig) {
        config = newConfig
        configManager.config = newConfig
    }

    func resetConfig() {
        configManager.resetToDefault()
        config = configManager.config
    }

    // MARK: - 通知

    private func sendNotification(result: AnalysisResult) {
        let center = UNUserNotificationCenter.current()

        let content = UNMutableNotificationContent()
        content.title = "MacClean 系统分析"
        content.subtitle = result.summary

        let count = result.processes.filter { $0.action == "kill" }.count
        if count > 0 {
            content.body = "发现 \(count) 个建议终止的进程"
        } else {
            content.body = "当前系统状态: \(result.overallRisk == "high" ? "异常" : result.overallRisk == "medium" ? "需关注" : "正常")"
        }
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
        center.add(request) { error in
            if let error = error {
                FileHandle.standardError.write(
                    Data("[MacClean] 通知发送失败: \(error.localizedDescription)\n".utf8))
            }
        }
    }
}
