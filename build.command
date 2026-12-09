#!/bin/bash
#
#  一键编译脚本 · AutoTiming32 for macOS
#
#  用法：双击本文件即可。
#  首次运行如果提示"无法打开，因为来自身份不明的开发者"：
#    右键 → 打开 → 在弹窗里再点"打开"。
#  如果连右键打开都不行，打开「终端」，cd 到本目录，执行：
#    chmod +x build.command && ./build.command
#

set -e
cd "$(dirname "$0")"

APP_NAME="自动切换显示器模式"
BUNDLE_ID="com.autotiming32.mac"
VERSION="1.0.0"
OUT_DIR="dist"
APP_PATH="$OUT_DIR/$APP_NAME.app"

echo "==============================================="
echo "  AutoTiming32 for macOS · 编译脚本"
echo "==============================================="
echo

# ---------- 1. 检查编译环境 ----------
echo "[1/5] 检查编译环境…"
if ! xcode-select -p >/dev/null 2>&1; then
    echo
    echo "  ✗ 没有找到 Xcode 命令行工具。"
    echo
    echo "  请先在「终端」里执行下面这一行（会弹窗，点“安装”）："
    echo
    echo "      xcode-select --install"
    echo
    echo "  装完（大约几分钟）再双击本脚本。"
    echo
    read -n 1 -s -r -p "  按任意键退出…"
    exit 1
fi
echo "  ✓ $(xcode-select -p)"

if ! command -v swiftc >/dev/null 2>&1; then
    echo
    echo "  ✗ 找不到 swiftc。请确认 Xcode 命令行工具安装完整："
    echo "      sudo xcode-select --reset"
    echo
    read -n 1 -s -r -p "  按任意键退出…"
    exit 1
fi
echo "  ✓ $(swiftc --version 2>&1 | head -1)"
echo

# ---------- 2. 检查源码 ----------
echo "[2/5] 检查源码…"
if [ ! -f "main.swift" ]; then
    echo "  ✗ 找不到 main.swift，请确认本脚本和 main.swift 在同一个文件夹里。"
    read -n 1 -s -r -p "  按任意键退出…"
    exit 1
fi
echo "  ✓ main.swift ($(wc -l < main.swift | tr -d ' ') 行)"
echo

# ---------- 3. 编译 ----------
echo "[3/5] 编译中（大约 10~30 秒）…"
rm -rf "$OUT_DIR"
mkdir -p "$APP_PATH/Contents/MacOS"
mkdir -p "$APP_PATH/Contents/Resources"

# 注意：-O 优化 + 关掉大部分警告，避免刷屏
if ! swiftc \
    -O \
    -o "$APP_PATH/Contents/MacOS/AutoTiming32Mac" \
    main.swift \
    -framework Cocoa \
    -framework CoreGraphics \
    -framework IOKit \
    2> build.log
then
    echo
    echo "  ✗ 编译失败。下面是错误信息："
    echo "  ------------------------------------------------"
    cat build.log
    echo "  ------------------------------------------------"
    echo
    echo "  请把上面这段完整内容发给我，我来修。"
    echo "  日志也留在：$(pwd)/build.log"
    echo
    read -n 1 -s -r -p "  按任意键退出…"
    exit 1
fi
echo "  ✓ 编译完成"

# ---------- 4. 组装 .app ----------
echo "[4/5] 组装 .app 包…"

cat > "$APP_PATH/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundleDisplayName</key>
    <string>$APP_NAME</string>
    <key>CFBundleExecutable</key>
    <string>AutoTiming32Mac</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleVersion</key>
    <string>$VERSION</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleSignature</key>
    <string>????</string>
    <key>LSMinimumSystemVersion</key>
    <string>10.15</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
</dict>
</plist>
PLIST

chmod +x "$APP_PATH/Contents/MacOS/AutoTiming32Mac"

# 本地临时签名：避免每次运行都被系统拦（不需要开发者账号）
codesign --force --deep --sign - "$APP_PATH" 2>/dev/null || \
    echo "  · 临时签名跳过（不影响运行，首次打开需右键→打开）"

echo "  ✓ $APP_PATH"

# ---------- 5. 完成 ----------
echo "[5/5] 完成"
echo
echo "==============================================="
echo "  编译成功！"
echo
echo "  程序位置："
echo "    $(pwd)/$APP_PATH"
echo
echo "  现在会自动打开它。以后直接双击这个 .app 即可。"
echo
echo "  想发给别人：把整个 “$OUT_DIR” 文件夹压缩成 zip 发过去，"
echo "  对方解压后双击即可（首次打开可能需要右键 → 打开）。"
echo "==============================================="
echo

open "$APP_PATH" 2>/dev/null || true

# 把编译日志清掉（成功时不需要）
rm -f build.log

read -n 1 -s -r -p "按任意键关闭本窗口…"
