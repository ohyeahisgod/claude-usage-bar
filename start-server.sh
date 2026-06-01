#!/usr/bin/env bash
# Convenience launcher for the local usage API.
#   ./start-server.sh       # Claude scraper mode
#   ./start-server.sh fake  # fake data mode, no login or scraping needed
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
cd "$HERE"

if [[ "${1:-}" == "fake" ]]; then
  export FAKE_MODE=1
  echo "starting API in FAKE_MODE (no scraping)"
else
  echo "starting API for Claude"
fi

exec node server/index.js
