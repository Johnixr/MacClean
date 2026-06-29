import AppKit

// 纯代码启动 AppKit 应用
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory) // 不显示 Dock 图标 (配合 LSUIElement)
app.run()
// applicationDidFinishLaunching 会在 run() 内自动触发
