#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SOURCE_FILE="$ROOT_DIR/Sources/ClaudeZhLauncher/ClaudeZhLauncher.swift"
INFO_PLIST="$ROOT_DIR/Resources/Info.plist"
ICONSET="$ROOT_DIR/Resources/AppIcon.iconset"
BUILD_DIR="$ROOT_DIR/.build"
APP_DIR="$BUILD_DIR/Claude 中文启动器.app"
OUTPUT_DIR="$ROOT_DIR/dist"
OUTPUT_ZIP="$OUTPUT_DIR/Claude-Chinese-Launcher-macOS-universal.zip"

mkdir -p "$BUILD_DIR" "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources" "$OUTPUT_DIR"

swiftc -parse-as-library -O -target arm64-apple-macosx13.0 \
    -framework AppKit -framework SwiftUI \
    -o "$BUILD_DIR/ClaudeZhLauncher-arm64" "$SOURCE_FILE"

swiftc -parse-as-library -O -target x86_64-apple-macosx13.0 \
    -framework AppKit -framework SwiftUI \
    -o "$BUILD_DIR/ClaudeZhLauncher-x86_64" "$SOURCE_FILE"

lipo -create \
    "$BUILD_DIR/ClaudeZhLauncher-arm64" \
    "$BUILD_DIR/ClaudeZhLauncher-x86_64" \
    -output "$APP_DIR/Contents/MacOS/ClaudeZhLauncher"

cp "$INFO_PLIST" "$APP_DIR/Contents/Info.plist"
iconutil --convert icns "$ICONSET" --output "$APP_DIR/Contents/Resources/AppIcon.icns"
codesign --force --deep --sign - "$APP_DIR"
codesign --verify --deep --strict "$APP_DIR"

ditto -c -k --sequesterRsrc --keepParent "$APP_DIR" "$OUTPUT_ZIP"
printf 'Built %s\n' "$OUTPUT_ZIP"
