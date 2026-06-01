# Claude Usage Bar

A small native macOS menu bar app that shows your Claude usage locally.
The menu bar stays compact with an icon only; click it to see 5-hour and weekly
usage progress bars, reset times, refresh, and open-page controls.

It runs two local pieces:

- a Node API on `127.0.0.1:7424` that reads your Claude usage page with Puppeteer
- a Swift/AppKit menu bar app that polls that API and renders the status item

Your Claude login stays on your own Mac. Cookies are saved in
`server/user-data/`, which is ignored by git and must never be committed.

## Quick Install

Requirements:

- macOS 13 or newer
- Node 20 or newer
- Xcode command line tools: `xcode-select --install`

Install everything:

```bash
git clone https://github.com/ohyeahisgod/claude-usage-bar.git
cd claude-usage-bar
./install.sh
```

During install, a Chromium window opens. Log in to Claude, wait until the Claude
UI loads, then close the Chromium window. The installer then starts the local
API and the menu bar app automatically at login.

## Ask Claude To Install It

If you want Claude Code to install this for you, paste:

```text
Please install this GitHub project on my Mac:
https://github.com/ohyeahisgod/claude-usage-bar

Clone it, run ./install.sh, let me log in to Claude in the Chromium window,
then verify http://127.0.0.1:7424/health and confirm the menu bar app is running.
Do not commit or upload server/user-data, logs, cache files, or build artifacts.
```

## Manual Development

Install dependencies:

```bash
npm ci
```

Log in to Claude once:

```bash
npm run login
```

Start the API:

```bash
./start-server.sh
```

Use fake data without logging in:

```bash
./start-server.sh fake
```

Build and launch the app:

```bash
cd mac-app
./run.sh
```

## Local API

Endpoints:

| Method | Path | Description |
| --- | --- | --- |
| GET | `/health` | local liveness check |
| GET | `/usage` | latest cached Claude usage |
| POST | `/refresh` | force a scrape now |
| GET | `/usage/fake` | sample payload for UI testing |

Example response:

```json
{
  "ok": true,
  "product": "Claude",
  "session_used": 28,
  "session_left": 72,
  "session_reset_in": "3h",
  "week_used": 32,
  "week_left": 68,
  "week_reset_in": "Sat 12:59 PM",
  "fetched_at": "2026-04-18T07:19:42.721Z",
  "source": "https://claude.ai/settings/usage"
}
```

## Configuration

| Variable | Default | Meaning |
| --- | --- | --- |
| `PORT` | `7424` | local API port |
| `CLAUDE_USAGE_URLS` | Claude settings URLs | comma-separated URLs to try |
| `REFRESH_MS` | `300000` | background scrape interval |
| `USER_DATA_DIR` | `server/user-data` | Puppeteer profile directory |
| `HEADLESS` | `new` | set `false` for a visible browser |
| `FAKE_MODE` | unset | set `1` to disable scraping and return fake usage |
| `CLAUDE_USAGE_API` | `http://127.0.0.1:7424` | API URL used by the macOS app |
| `CLAUDE_USAGE_POLL_SECONDS` | `30` | app polling interval |

## Privacy

This project is local-first:

- no server is deployed
- the API binds to `127.0.0.1`
- your Claude password is never handled by this app
- the Chromium profile in `server/user-data/` is private and gitignored
- logs, cache, debug HTML, dependencies, and build output are gitignored

Before publishing changes, run:

```bash
npm test
npm run check:public
git status --ignored --short
```

## Troubleshooting

If usage stops updating, Claude may have changed its settings page.

Useful commands:

```bash
HEADLESS=false npm run scrape:once
./launchd/install-autostart.sh --logs
```

When parsing fails, the scraper writes the last page HTML to
`server/last-page.html` for local debugging. That file is private runtime data
and is ignored by git.

## Uninstall

```bash
./launchd/uninstall-autostart.sh
```

This unloads the login items and removes their plist files. The project folder,
local profile, dependencies, app bundle, and logs are left in place so you can
inspect or delete them yourself.
