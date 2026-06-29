# MacClean

A lightweight macOS menu bar app that monitors system resources and uses AI to analyze abnormal processes.

![macOS 13+](https://img.shields.io/badge/macOS-13%2B-blue) ![Swift 5.9+](https://img.shields.io/badge/Swift-5.9%2B-orange) ![License](https://img.shields.io/badge/license-MIT-green)

## Features

- **Menu Bar Monitor** — Real-time CPU, memory, and system pressure metrics in your menu bar
- **AI-Powered Analysis** — Automatically triggers AI analysis when resource usage exceeds thresholds
- **Process Recommendations** — AI identifies problematic processes and suggests actions (kill/monitor)
- **Configurable Thresholds** — Customize CPU, memory, and change-detection thresholds
- **Native & Lightweight** — Pure Swift + AppKit, no Electron, ~500KB binary

## Screenshots

The app lives in your menu bar. Click the icon to see real-time metrics and AI analysis results.

## Requirements

- macOS 13.0 (Ventura) or later
- Apple Silicon (arm64) — *Intel support can be added by adjusting the build target*
- An OpenAI-compatible API key (e.g., [ZhiPu AI / GLM](https://open.bigmodel.cn), OpenAI, etc.)

## Quick Start

### 1. Clone and configure

```bash
git clone https://github.com/YOUR_USERNAME/MacClean.git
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

> **Tip:** You can also copy `.secrets.example.json` as a template:
> ```bash
> cp .secrets.example.json .local-secrets.json
> # Then edit .local-secrets.json with your real API key
> ```

### 2. Build

```bash
./build.sh
```

### 3. Run

```bash
open build/MacClean.app
```

The app will appear as an icon in your menu bar. Click it to see the dashboard.

## Configuration

### API Settings

MacClean works with any OpenAI-compatible chat completions API. Configure in `.local-secrets.json` or via the Settings panel:

| Field | Description | Example |
|-------|-------------|---------|
| `apiBaseURL` | Chat completions endpoint | `https://open.bigmodel.cn/api/paas/v4/chat/completions` |
| `apiKey` | Your API key | `sk-...` |
| `model` | Model name | `glm-4-flash`, `gpt-4o-mini` |

### Monitoring Thresholds

Configure via the Settings panel (click the gear icon):

| Setting | Default | Description |
|---------|---------|-------------|
| CPU Threshold | 70% | Trigger AI analysis when CPU exceeds this |
| Memory Threshold | 75% | Trigger when memory pressure exceeds this |
| Change Threshold | 25% | Trigger on rapid resource changes |
| Check Interval | 60s | Sampling interval (10–300s recommended) |

## Architecture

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

**Key design decisions:**

- **Pure AppKit entry point** (`NSApplication` + `NSStatusBar`) instead of SwiftUI `MenuBarExtra` for maximum compatibility across macOS versions
- **Async process execution** using `withCheckedThrowingContinuation` to avoid blocking Swift's cooperative thread pool
- **Local secrets** stored in `.local-secrets.json` (gitignored), never committed to the repo

## Building from Source

```bash
./build.sh           # Build to build/ directory
./build.sh install   # Build and copy to /Applications
```

The build script uses `swiftc` directly (no SwiftPM or Xcode required).

## License

MIT License. See [LICENSE](LICENSE) for details.
