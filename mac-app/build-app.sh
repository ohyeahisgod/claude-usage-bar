#!/usr/bin/env bash
# Build ClaudeUsageBar as a proper .app bundle so NSStatusBar + LSUIElement
# behave correctly (otherwise the swift-build binary shows up in the Dock
# and can't participate in the menu bar the way a real app does).
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
cd "$HERE"

APP_NAME="ClaudeUsageBar"
APP_DIR="build/${APP_NAME}.app"
BIN_DIR="${APP_DIR}/Contents/MacOS"
RES_DIR="${APP_DIR}/Contents/Resources"

echo "▶ swift build -c release"
swift build -c release

echo "▶ assembling ${APP_DIR}"
rm -rf "${APP_DIR}"
mkdir -p "${BIN_DIR}" "${RES_DIR}"

cp ".build/release/${APP_NAME}" "${BIN_DIR}/${APP_NAME}"
cp "Resources/Info.plist" "${APP_DIR}/Contents/Info.plist"

# Ad-hoc codesign so Gatekeeper on modern macOS still lets it run locally.
codesign --force --sign - "${APP_DIR}" >/dev/null 2>&1 || true

echo "✅ built ${APP_DIR}"
echo "   open with: open \"${APP_DIR}\""
