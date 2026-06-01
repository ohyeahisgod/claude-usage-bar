#!/usr/bin/env bash
# Install two macOS LaunchAgents so the scraper API and the menu bar app
# start automatically whenever you log in, and get restarted if they die.
#
#   ./install-autostart.sh          install + load both agents
#   ./install-autostart.sh --status show load state
#   ./install-autostart.sh --logs   tail the server log
#
# Uninstall with:  ./uninstall-autostart.sh
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
PROJECT_ROOT="$(cd "${HERE}/.." && pwd)"
AGENTS_DIR="${HOME}/Library/LaunchAgents"

SERVER_LABEL="local.claude-usage-bar.server"
APP_LABEL="local.claude-usage-bar.app"
SERVER_PLIST="${AGENTS_DIR}/${SERVER_LABEL}.plist"
APP_PLIST="${AGENTS_DIR}/${APP_LABEL}.plist"

NODE_BIN="$(command -v node || true)"
if [[ -z "${NODE_BIN}" ]]; then
  echo "❌ 'node' not found in PATH. Install Node (brew install node) and re-run." >&2
  exit 1
fi

APP_BIN="${PROJECT_ROOT}/mac-app/build/ClaudeUsageBar.app/Contents/MacOS/ClaudeUsageBar"
APP_BUNDLE="${PROJECT_ROOT}/mac-app/build/ClaudeUsageBar.app"
SERVER_SCRIPT="${PROJECT_ROOT}/server/index.js"
LOG_DIR="${PROJECT_ROOT}/logs"

case "${1:-install}" in
  --status)
    echo "--- launchctl list ---"
    launchctl list | grep -E "claude-usage-bar" || echo "(no agents loaded)"
    echo
    echo "--- agent files ---"
    ls -la "${SERVER_PLIST}" "${APP_PLIST}" 2>/dev/null || echo "(not installed yet)"
    exit 0
    ;;
  --logs)
    tail -n 200 -F "${LOG_DIR}/server.out.log" "${LOG_DIR}/server.err.log" 2>/dev/null
    exit 0
    ;;
esac

# --- sanity checks ---------------------------------------------------------

if [[ ! -x "${APP_BIN}" ]]; then
  echo "❌ app binary missing: ${APP_BIN}"
  echo "   run 'cd mac-app && ./build-app.sh' first."
  exit 1
fi
if [[ ! -f "${SERVER_SCRIPT}" ]]; then
  echo "❌ server script missing: ${SERVER_SCRIPT}"
  exit 1
fi
if [[ ! -d "${PROJECT_ROOT}/node_modules" ]]; then
  echo "❌ node_modules missing — run 'npm install' in ${PROJECT_ROOT} first."
  exit 1
fi

mkdir -p "${AGENTS_DIR}" "${LOG_DIR}"

# --- generate plists -------------------------------------------------------

write_server_plist() {
  cat > "${SERVER_PLIST}" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>${SERVER_LABEL}</string>

    <key>ProgramArguments</key>
    <array>
        <string>${NODE_BIN}</string>
        <string>${SERVER_SCRIPT}</string>
    </array>

    <key>WorkingDirectory</key>
    <string>${PROJECT_ROOT}</string>

    <key>EnvironmentVariables</key>
    <dict>
        <key>PATH</key>
        <string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin</string>
        <key>NODE_ENV</key>
        <string>production</string>
    </dict>

    <!-- Start at login, keep running, restart if it dies. -->
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>ThrottleInterval</key>
    <integer>10</integer>

    <key>StandardOutPath</key>
    <string>${LOG_DIR}/server.out.log</string>
    <key>StandardErrorPath</key>
    <string>${LOG_DIR}/server.err.log</string>

    <!-- Start only after the network is up, not during early boot. -->
    <key>LimitLoadToSessionType</key>
    <string>Aqua</string>
</dict>
</plist>
PLIST
}

write_app_plist() {
  cat > "${APP_PLIST}" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>${APP_LABEL}</string>

    <!-- Launch the binary inside the .app bundle directly so LSUIElement /
         Info.plist are honoured (no Dock icon, stays in the menu bar). -->
    <key>ProgramArguments</key>
    <array>
        <string>${APP_BIN}</string>
    </array>

    <key>EnvironmentVariables</key>
    <dict>
        <key>CLAUDE_USAGE_API</key>
        <string>http://127.0.0.1:7424</string>
        <key>CLAUDE_USAGE_POLL_SECONDS</key>
        <string>30</string>
    </dict>

    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>ThrottleInterval</key>
    <integer>10</integer>

    <key>StandardOutPath</key>
    <string>${LOG_DIR}/app.out.log</string>
    <key>StandardErrorPath</key>
    <string>${LOG_DIR}/app.err.log</string>

    <key>LimitLoadToSessionType</key>
    <string>Aqua</string>
</dict>
</plist>
PLIST
}

write_server_plist
write_app_plist

echo "▶ wrote ${SERVER_PLIST}"
echo "▶ wrote ${APP_PLIST}"

# --- (re)load --------------------------------------------------------------

# Unload first if already loaded, so a re-run picks up plist changes.
launchctl bootout "gui/$(id -u)/${SERVER_LABEL}" 2>/dev/null || true
launchctl bootout "gui/$(id -u)/${APP_LABEL}"    2>/dev/null || true

# Kill any stray instances launched manually, otherwise KeepAlive will
# think the agent is unhealthy and throttle itself.
pkill -x ClaudeUsageBar 2>/dev/null || true
pkill -f "node.*server/index.js" 2>/dev/null || true
sleep 1

launchctl bootstrap "gui/$(id -u)" "${SERVER_PLIST}"
launchctl bootstrap "gui/$(id -u)" "${APP_PLIST}"

sleep 2

echo
echo "--- launchctl list ---"
launchctl list | grep -E "claude-usage-bar" || echo "(nothing loaded — check logs)"

echo
echo "✅ installed. Both will start automatically on every login."
echo "   logs:        ${LOG_DIR}/"
echo "   status:      ./install-autostart.sh --status"
echo "   live logs:   ./install-autostart.sh --logs"
echo "   uninstall:   ./uninstall-autostart.sh"
