#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="TodoList"
BUNDLE_ID="com.jeremy.todolist"
VERSION="1.0.0"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/${APP_NAME}.app"
INSTALL_MODE=""
INSTALL_DIR="/Applications"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --install)
      INSTALL_MODE="yes"
      shift
      ;;
    --install-dir)
      INSTALL_MODE="yes"
      INSTALL_DIR="$2"
      shift 2
      ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 1
      ;;
  esac
done

echo "==> [1/4] Building release binary (arm64 SwiftUI + SQLite3)..."
cd "$ROOT_DIR"
mkdir -p /tmp/swift-cache/clang /tmp/swift-cache/swiftpm
export CLANG_MODULE_CACHE_PATH=/tmp/swift-cache/clang
export SWIFTPM_MODULECACHE_OVERRIDE=/tmp/swift-cache/clang
export TMPDIR=/tmp
swift build -c release --disable-sandbox --cache-path /tmp/swift-cache/swiftpm --scratch-path "$ROOT_DIR/.build"
BIN_PATH="$(swift build -c release --disable-sandbox --cache-path /tmp/swift-cache/swiftpm --scratch-path "$ROOT_DIR/.build" --show-bin-path)/${APP_NAME}"
if [[ ! -f "$BIN_PATH" ]]; then
  echo "Error: release binary not found at $BIN_PATH" >&2
  exit 1
fi

echo "==> [2/4] Generating Aurora Titanium AppIcon.icns..."
rm -rf "$DIST_DIR/AppIcon.iconset" "$DIST_DIR/AppIcon.icns" "$DIST_DIR/AppIcon-preview.png"
mkdir -p "$DIST_DIR"
swift "$ROOT_DIR/scripts/generate_icon.swift" "$DIST_DIR/AppIcon.icns" "$DIST_DIR/AppIcon-preview.png"

echo "==> [3/4] Assembling ${APP_NAME}.app bundle..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/${APP_NAME}"
chmod +x "$APP_BUNDLE/Contents/MacOS/${APP_NAME}"
cp "$DIST_DIR/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"

cat > "$APP_BUNDLE/Contents/Info.plist" <<EOF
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
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.productivity</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

echo "==> [4/4] Signing ${APP_NAME}.app (local ad-hoc)..."
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"

echo "Built and signed: $APP_BUNDLE"

if [[ "$INSTALL_MODE" == "yes" ]]; then
  mkdir -p "$INSTALL_DIR"
  TARGET="$INSTALL_DIR/${APP_NAME}.app"
  echo "==> Installing to $TARGET ..."
  rm -rf "$TARGET"
  cp -R "$APP_BUNDLE" "$TARGET"
  echo "Installed successfully: $TARGET"
fi
