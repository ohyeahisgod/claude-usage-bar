const path = require('path');

const ROOT = path.resolve(__dirname, '..');

module.exports = {
  // Port that the local API listens on.
  port: Number(process.env.PORT || 7424),

  // Puppeteer persistent profile — first run you log in manually,
  // subsequent runs reuse the cookies / session.
  userDataDir: process.env.USER_DATA_DIR || path.join(__dirname, 'user-data'),

  // Where we store the last good scrape so the API can serve immediately
  // on startup even before the first scrape finishes.
  cacheFile: path.join(__dirname, 'cache.json'),

  // For debugging — we dump the last fetched HTML here when parsing fails.
  debugHtmlFile: path.join(__dirname, 'last-page.html'),

  // Claude usage page. Claude's UI has moved this around before, so keep
  // it configurable. We try these URLs in order until one of them parses.
  usageUrls: (process.env.CLAUDE_USAGE_URLS || [
    'https://claude.ai/settings/usage',
    'https://claude.ai/settings/billing',
    'https://claude.ai/settings',
  ].join(',')).split(',').map((s) => s.trim()).filter(Boolean),

  // How often we refresh in the background (ms). The menu bar app also
  // polls every 5 min, but the scraper keeps its own cache fresh.
  refreshIntervalMs: Number(process.env.REFRESH_MS || 5 * 60 * 1000),

  // Puppeteer headless by default after first login.
  headless: process.env.HEADLESS === 'false' ? false : 'new',

  // Navigation timeout (raised to allow Cloudflare challenge to clear).
  navTimeoutMs: 60_000,

  ROOT,
};
