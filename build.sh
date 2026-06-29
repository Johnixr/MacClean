#!/bin/bash
set -euo pipefail

# ============================================================
#  MacClean 构建脚本
#  用法: ./build.sh          (构建到 build/ 目录)
#       ./build.sh install  (构建并拷贝到 /Applications)
# ============================================================

APP_NAME="MacClean"
BUILD_DIR="$(cd "$(dirname "$0")" && pwd)/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"

echo "==> 清理旧构建..."
rm -rf "$BUILD_DIR"
mkdir -p "$MACOS_DIR"

echo "==> 编译 Swift 源码..."
SOURCES=(
    Sources/Models/SystemSnapshot.swift
    Sources/Models/AnalysisResult.swift
    Sources/Services/ConfigManager.swift
    Sources/Services/SystemMonitor.swift
    Sources/Services/AIService.swift
    Sources/Views/DashboardView.swift
    Sources/Views/SettingsView.swift
    Sources/MacCleanApp.swift
    Sources/main.swift
)

cd "$(dirname "$0")"

swiftc \
    -target arm64-apple-macos13.0 \
    -sdk "$(xcrun --show-sdk-path)" \
    -framework AppKit \
    -framework UserNotifications \
    -O \
    -o "$MACOS_DIR/$APP_NAME" \
    "${SOURCES[@]}"

echo "==> 打包资源..."
cp Info.plist "$CONTENTS/Info.plist"

# 签名 (Ad-hoc, 开发阶段足够)
echo "==> 签名..."
codesign --force --sign - "$APP_BUNDLE" 2>/dev/null || true

echo "==> 构建完成: $APP_BUNDLE"

# 如果参数包含 install, 则拷贝到 /Applications
if [ "${1:-}" = "install" ]; then
    echo "==> 安装到 /Applications..."
    cp -R "$APP_BUNDLE" /Applications/
    echo "==> 已安装到 /Applications/$APP_NAME.app"
fi

echo ""
echo "启动方式:"
echo "  open $APP_BUNDLE"
echo "  或"
echo "  $MACOS_DIR/$APP_NAME"
