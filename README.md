# MacClean

**[English](#english)** | **[中文](#中文)**

---

## English

A lightweight macOS menu bar app that monitors system resources and uses AI to analyze abnormal processes.

![macOS 13+](https://img.shields.io/badge/macOS-13%2B-blue) ![Swift 5.9+](https://img.shields.io/badge/Swift-5.9%2B-orange) ![License](https://img.shields.io/badge/license-MIT-green)

### Features

- **Menu Bar Monitor** — Real-time CPU, memory, and system pressure metrics in your menu bar
- **AI-Powered Analysis** — Automatically triggers AI analysis when resource usage exceeds thresholds
- **Process Recommendations** — AI identifies problematic processes and suggests actions (kill/monitor)
- **Configurable Thresholds** — Customize CPU, memory, and change-detection thresholds
- **Native & Lightweight** — Pure Swift + AppKit, no Electron, ~500KB binary

### Requirements

- macOS 13.0 (Ventura) or later
- Apple Silicon (arm64) — *Intel support can be added by adjusting the build target*
- An OpenAI-compatible API key (e.g., [ZhiPu AI / GLM](https://open.bigmodel.cn), OpenAI, etc.)

### Quick Start

**1. Clone and configure**

```bash
git clone https://github.com/Johnixr/MacClean.git
cd MacClean
```

Create a `.local-secrets.json` file in the project root with your API credentials:

```json
{
    "apiBaseURL": "https://open.bigmodel.cn/api/paas/v4/chat/completions",
    "apiKey": "YOUR_API_KEY_HERE",
    "model": "glm-4-flash"
}
```

> **Tip:** You can also copy the example template:
> ```bash
> cp .secrets.example.json .local-secrets.json
> # Then edit .local-secrets.json with your real API key
> ```

**2. Build**

```bash
./build.sh
```

**3. Run**

```bash
open build/MacClean.app
```

The app will appear as an icon in your menu bar. Click it to see the dashboard.

### Configuration

**API Settings**

MacClean works with any OpenAI-compatible chat completions API. Configure in `.local-secrets.json` or via the Settings panel:

| Field | Description | Example |
|-------|-------------|---------|
| `apiBaseURL` | Chat completions endpoint | `https://open.bigmodel.cn/api/paas/v4/chat/completions` |
| `apiKey` | Your API key | `sk-...` |
| `model` | Model name | `glm-4-flash`, `gpt-4o-mini` |

**Monitoring Thresholds**

Configure via the Settings panel (click the gear icon):

| Setting | Default | Description |
|---------|---------|-------------|
| CPU Threshold | 70% | Trigger AI analysis when CPU exceeds this |
| Memory Threshold | 75% | Trigger when memory pressure exceeds this |
| Change Threshold | 25% | Trigger on rapid resource changes |
| Check Interval | 60s | Sampling interval (10–300s recommended) |

### Architecture

```
Sources/
├── main.swift                  # AppKit entry point
├── MacCleanApp.swift           # AppDelegate + ViewModel
├── Models/
│   ├── SystemSnapshot.swift    # System data models
│   └── AnalysisResult.swift    # AI result models
├── Services/
│   ├── SystemMonitor.swift     # CPU/memory/process sampling
│   ├── AIService.swift         # OpenAI-compatible API client
│   └── ConfigManager.swift     # Persistent configuration
└── Views/
    ├── DashboardView.swift     # Menu bar popover panel
    └── SettingsView.swift      # Settings window
```

Key design decisions:

- **Pure AppKit entry point** (`NSApplication` + `NSStatusBar`) instead of SwiftUI `MenuBarExtra` for maximum compatibility across macOS versions
- **Async process execution** using `withCheckedThrowingContinuation` to avoid blocking Swift's cooperative thread pool
- **Local secrets** stored in `.local-secrets.json` (gitignored), never committed to the repo

### Building from Source

```bash
./build.sh           # Build to build/ directory
./build.sh install   # Build and copy to /Applications
```

The build script uses `swiftc` directly (no SwiftPM or Xcode required).

---

## 中文

一款轻量级 macOS 菜单栏应用，实时监控系统资源，并借助 AI 智能分析异常进程。

![macOS 13+](https://img.shields.io/badge/macOS-13%2B-blue) ![Swift 5.9+](https://img.shields.io/badge/Swift-5.9%2B-orange) ![License](https://img.shields.io/badge/license-MIT-green)

### 功能特性

- **菜单栏监控** — 实时显示 CPU、内存和系统压力等关键指标
- **AI 智能分析** — 资源使用超阈值时自动触发 AI 分析
- **进程建议** — AI 识别问题进程并给出操作建议（终止/观察）
- **可配置阈值** — 自定义 CPU、内存和变化检测阈值
- **原生轻量** — 纯 Swift + AppKit 构建，无 Electron，二进制约 500KB

### 系统要求

- macOS 13.0 (Ventura) 或更高版本
- Apple Silicon (arm64) — *如需 Intel 支持，调整编译目标即可*
- 一个兼容 OpenAI 的 API Key（如 [智谱 AI / GLM](https://open.bigmodel.cn)、OpenAI 等）

### 快速开始

**1. 克隆并配置**

```bash
git clone https://github.com/Johnixr/MacClean.git
cd MacClean
```

在项目根目录创建 `.local-secrets.json`，填入你的 API 凭据：

```json
{
    "apiBaseURL": "https://open.bigmodel.cn/api/paas/v4/chat/completions",
    "apiKey": "在此填入你的 API Key",
    "model": "glm-4-flash"
}
```

> **提示：** 也可以直接复制示例模板：
> ```bash
> cp .secrets.example.json .local-secrets.json
> # 然后编辑 .local-secrets.json 填入真实 API Key
> ```

**2. 编译**

```bash
./build.sh
```

**3. 运行**

```bash
open build/MacClean.app
```

应用会以图标形式出现在菜单栏，点击即可查看仪表盘。

### 配置说明

**API 设置**

MacClean 兼容任何 OpenAI 格式的 Chat Completions API。可在 `.local-secrets.json` 或设置面板中配置：

| 字段 | 说明 | 示例 |
|------|------|------|
| `apiBaseURL` | Chat Completions 接口地址 | `https://open.bigmodel.cn/api/paas/v4/chat/completions` |
| `apiKey` | API Key | `sk-...` |
| `model` | 模型名称 | `glm-4-flash`、`gpt-4o-mini` |

**监控阈值**

在设置面板中调整（点击齿轮图标）：

| 设置项 | 默认值 | 说明 |
|--------|--------|------|
| CPU 阈值 | 70% | CPU 使用率超过此值时触发 AI 分析 |
| 内存阈值 | 75% | 内存压力超过此值时触发分析 |
| 变化阈值 | 25% | 资源急剧变化时触发分析 |
| 采样间隔 | 60秒 | 数据采集间隔（建议 10–300 秒） |

### 项目结构

```
Sources/
├── main.swift                  # AppKit 入口
├── MacCleanApp.swift           # AppDelegate + ViewModel
├── Models/
│   ├── SystemSnapshot.swift    # 系统数据模型
│   └── AnalysisResult.swift    # AI 分析结果模型
├── Services/
│   ├── SystemMonitor.swift     # CPU/内存/进程采样
│   ├── AIService.swift         # OpenAI 兼容 API 客户端
│   └── ConfigManager.swift     # 持久化配置管理
└── Views/
    ├── DashboardView.swift     # 菜单栏弹出面板
    └── SettingsView.swift      # 设置窗口
```

关键设计决策：

- **纯 AppKit 入口**（`NSApplication` + `NSStatusBar`）而非 SwiftUI `MenuBarExtra`，确保跨 macOS 版本兼容性
- **异步进程执行** — 使用 `withCheckedThrowingContinuation` 避免阻塞 Swift 协作线程池
- **本地密钥** — 存储在 `.local-secrets.json`（已被 gitignore），不会提交到仓库

### 从源码编译

```bash
./build.sh           # 编译到 build/ 目录
./build.sh install   # 编译并安装到 /Applications
```

编译脚本直接使用 `swiftc`，无需 SwiftPM 或 Xcode。

---

## License / 许可证

MIT License. See [LICENSE](LICENSE) for details.

MIT 许可证，详见 [LICENSE](LICENSE)。
