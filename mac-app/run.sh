#!/usr/bin/env bash
# Build + launch the menu bar app.
#
#   ./run.sh       # real API (http://127.0.0.1:7424)
#   ./run.sh fake  # same API, expecting ./start-server.sh fake in another shell
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
cd "$HERE"

./build-app.sh

MODE="${1:-real}"
if [[ "$MODE" == "fake" ]]; then
  export CLAUDE_USAGE_API="http://127.0.0.1:7424"
  echo "pointing at local fake-mode server"
  echo "make sure ./start-server.sh fake is running first."
fi

# Kill any previous instance so we don't end up with two menu bar items.
pkill -x ClaudeUsageBar 2>/dev/null || true

open "build/ClaudeUsageBar.app"
echo "launched - look at the top-right of your menu bar."
