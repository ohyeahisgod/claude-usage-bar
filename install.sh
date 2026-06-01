#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

need() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Missing required command: $1" >&2
    echo "$2" >&2
    exit 1
  fi
}

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Claude Usage Bar is a macOS menu bar app and must be installed on macOS." >&2
  exit 1
fi

need node "Install Node 20 or newer, then run ./install.sh again."
need npm "Install npm with Node, then run ./install.sh again."
need swift "Install Xcode command line tools with: xcode-select --install"
need curl "curl is required to verify the local API."

NODE_MAJOR="$(node -p "Number(process.versions.node.split('.')[0])")"
if [[ "$NODE_MAJOR" -lt 20 ]]; then
  echo "Node 20 or newer is required. Current version: $(node -v)" >&2
  exit 1
fi

echo "Installing npm dependencies..."
npm ci

echo "Building the native menu bar app..."
(cd mac-app && ./build-app.sh)

echo
echo "A Chromium window will open. Log in to Claude, wait for the Claude UI, then close that window."
npm run login

echo
echo "Installing login items..."
./launchd/install-autostart.sh

echo "Verifying the local API..."
for _ in 1 2 3 4 5 6 7 8 9 10; do
  if curl -fsS "http://127.0.0.1:7424/health" >/dev/null 2>&1; then
    echo "Claude Usage Bar is installed and running."
    exit 0
  fi
  sleep 1
done

echo "Install finished, but the API health check did not respond yet." >&2
echo "Run ./launchd/install-autostart.sh --logs to inspect server logs." >&2
exit 1
