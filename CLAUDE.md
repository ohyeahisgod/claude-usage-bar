# Claude Usage Bar - Agent Notes

This repository is safe to share publicly only if runtime data stays out of git.

## Install

Use:

```bash
./install.sh
```

Manual development flow:

```bash
npm ci
npm test
npm run check:public
./start-server.sh fake
cd mac-app && ./build-app.sh
```

## Privacy rules

Never commit these paths or generated files:

- `server/user-data/`
- `server/cache.json`
- `server/last-page.html`
- `logs/`
- `node_modules/`
- `mac-app/.build/`
- `mac-app/build/`
- `.env` or `.env.*`

`server/user-data/` contains the local Chromium profile after the user logs in
to Claude. Treat it as private credentials.

## Scope

This public version is Claude-only. Do not add local IDE task monitors,
personal notification hooks, or machine-specific absolute paths. Keep the local
API bound to `127.0.0.1`.
