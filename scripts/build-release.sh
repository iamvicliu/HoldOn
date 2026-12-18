#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="LaunchGrace"
VERSION="1.0.0"
BUNDLE_ID="com.launchgrace.app"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
SIGN_IDENTITY="${CODESIGN_IDENTITY:--}"

cd "$ROOT_DIR"

BUILD_SYS_ARGS=()
if ! swift build --help >/dev/null 2>&1; then
  exit 1
fi
# 兼容纯 Command Line Tools 环境下 Swift 6.4 XCBuild 初始化异常
if swift build --build-system native --show-bin-path >/dev/null 2>&1; then
  BUILD_SYS_ARGS=(--build-system native)
fi

echo "==> 1. Running self-tests..."
swift run "${BUILD_SYS_ARGS[@]}" LaunchGraceSelfTest

echo "==> 2. Building release binary..."
swift build -c release "${BUILD_SYS_ARGS[@]}"
BIN_PATH="$(swift build -c release "${BUILD_SYS_ARGS[@]}" --show-bin-path)/$APP_NAME"
if [[ ! -x "$BIN_PATH" ]]; then
  echo "Error: release binary not found at $BIN_PATH" >&2
  exit 1
fi

echo "==> 3. Generating AppIcon.icns..."
rm -rf "$DIST_DIR"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
swift "$ROOT_DIR/scripts/generate-icon.swift" "$DIST_DIR/AppIcon.iconset"
iconutil -c icns "$DIST_DIR/AppIcon.iconset" -o "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
rm -rf "$DIST_DIR/AppIcon.iconset"

echo "==> 4. Assembling $APP_NAME.app..."
cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

cat > "$APP_BUNDLE/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSAppleEventsUsageDescription</key>
    <string>LaunchGrace 需要访问 System Events 以读取和管理你的 macOS 系统登录项，方便一键将应用移入延迟启动或移回系统登录项。</string>
</dict>
</plist>
PLIST

echo "==> 5. Code signing (identity: $SIGN_IDENTITY)..."
codesign --force --deep --sign "$SIGN_IDENTITY" "$APP_BUNDLE"
codesign --verify --verbose "$APP_BUNDLE"

echo "==> 6. Packaging DMG..."
DMG_STAGE="$DIST_DIR/dmg-stage"
DMG_PATH="$DIST_DIR/${APP_NAME}-${VERSION}.dmg"
mkdir -p "$DMG_STAGE"
cp -R "$APP_BUNDLE" "$DMG_STAGE/"
ln -s /Applications "$DMG_STAGE/Applications"
hdiutil create -volname "$APP_NAME" -srcfolder "$DMG_STAGE" -ov -format UDZO "$DMG_PATH" >/dev/null
rm -rf "$DMG_STAGE"

echo ""
echo "Done!"
echo "  App: $APP_BUNDLE ($(du -sh "$APP_BUNDLE" | awk '{print $1}'))"
echo "  DMG: $DMG_PATH ($(du -sh "$DMG_PATH" | awk '{print $1}'))"
