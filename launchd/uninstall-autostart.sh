#!/usr/bin/env bash
# Unload + remove both LaunchAgents.
set -euo pipefail

AGENTS_DIR="${HOME}/Library/LaunchAgents"
SERVER_LABEL="local.claude-usage-bar.server"
APP_LABEL="local.claude-usage-bar.app"
SERVER_PLIST="${AGENTS_DIR}/${SERVER_LABEL}.plist"
APP_PLIST="${AGENTS_DIR}/${APP_LABEL}.plist"

launchctl bootout "gui/$(id -u)/${SERVER_LABEL}" 2>/dev/null || true
launchctl bootout "gui/$(id -u)/${APP_LABEL}"    2>/dev/null || true

pkill -x ClaudeUsageBar 2>/dev/null || true
pkill -f "node.*server/index.js" 2>/dev/null || true

rm -f "${SERVER_PLIST}" "${APP_PLIST}"

echo "✅ uninstalled. Both agents unloaded and plist files removed."
echo "   (node_modules, .app bundle, and logs are left in place.)"
