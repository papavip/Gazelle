#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
APP_NAME="Gazelle"
APP_BUNDLE="$PROJECT_DIR/build/$APP_NAME.app"
INSTALL_DIR="/Applications"

echo "=== Building $APP_NAME ==="
cd "$PROJECT_DIR"
swift build -c release

echo "=== Creating app bundle ==="
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# Executable
cp "$PROJECT_DIR/.build/release/$APP_NAME" "$APP_BUNDLE/Contents/MacOS/"

# Info.plist
cp "$PROJECT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/"

# Icon
echo "=== Generating icon ==="
swift "$SCRIPT_DIR/make-icon.swift" "$APP_BUNDLE/Contents/Resources"

echo "=== Installing to $INSTALL_DIR ==="
rm -rf "$INSTALL_DIR/$APP_NAME.app"
cp -R "$APP_BUNDLE" "$INSTALL_DIR/"

# LaunchServices に登録
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$INSTALL_DIR/$APP_NAME.app"

echo ""
echo "Done! $APP_NAME.app installed to $INSTALL_DIR"
echo "Spotlight / Alfred / Dock から起動できます"
