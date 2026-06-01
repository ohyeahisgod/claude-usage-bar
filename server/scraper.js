const fs = require('fs');
const puppeteer = require('puppeteer-extra');
const StealthPlugin = require('puppeteer-extra-plugin-stealth');

puppeteer.use(StealthPlugin());

const config = require('./config');
const { parseUsageText, parseUsageJson } = require('./parser');

/**
 * Launch a persistent browser — cookies survive between runs so we only
 * need to log in once (via `npm run login`).
 */
async function launch({ headless } = {}) {
  const browser = await puppeteer.launch({
    headless: headless ?? config.headless,
    userDataDir: config.userDataDir,
    defaultViewport: { width: 1280, height: 900 },
    args: [
      '--disable-blink-features=AutomationControlled',
      '--no-first-run',
      '--no-default-browser-check',
      '--disable-features=IsolateOrigins,site-per-process',
      '--disable-web-security',
    ],
  });
  return browser;
}

/**
 * Visit usage URLs until one of them parses successfully. Also listens
 * for any JSON response that looks like usage data, as a fallback.
 */
async function scrapeOnce({ headless } = {}) {
  const browser = await launch({ headless });
  const capturedJson = [];
  let lastHtml = '';
  let lastText = '';

  try {
    const page = await browser.newPage();

    page.on('response', async (res) => {
      try {
        const url = res.url();
        const ct = res.headers()['content-type'] || '';
        if (!ct.includes('application/json')) return;
        if (!/usage|limit|billing|rate/i.test(url)) return;
        const body = await res.json().catch(() => null);
        if (body) capturedJson.push({ url, body });
      } catch (_) {
        /* ignore */
      }
    });

    for (const url of config.usageUrls) {
      try {
        await page.goto(url, {
          waitUntil: 'networkidle2',
          timeout: config.navTimeoutMs,
        });
      } catch (err) {
        // networkidle2 can time out on long-poll pages — try anyway
      }

      // Give client-side rendering a moment.
      await new Promise((r) => setTimeout(r, 2500));

      // Detect and wait for Cloudflare challenge / Turnstile verification.
      const isCfChallenge = await page.evaluate(() => {
        const title = document.title || '';
        const body = document.body?.innerText || '';
        return /請稍候|Just a moment|Checking|Verify/.test(title)
          || /challenge-platform|cf-turnstile|正在執行安全驗證|Verifying you are human/.test(body + document.documentElement.innerHTML);
      }).catch(() => false);

      if (isCfChallenge) {
        // Wait up to 30s for Cloudflare to pass — poll every 2s.
        for (let i = 0; i < 15; i++) {
          await new Promise((r) => setTimeout(r, 2000));
          const stillCf = await page.evaluate(() => {
            const title = document.title || '';
            return /請稍候|Just a moment|Checking|Verify/.test(title)
              || /challenge-platform/.test(document.documentElement.innerHTML);
          }).catch(() => false);
          if (!stillCf) break;
        }
        // Extra wait for page to fully load after challenge clears.
        await new Promise((r) => setTimeout(r, 3000));
      }

      // If Claude redirected us to login, bail out early with a clear error.
      const here = page.url();
      if (/\/login|\/signin|\/auth/i.test(here)) {
        throw new Error(
          `Claude redirected to login (${here}). Run \`npm run login\` first.`,
        );
      }

      lastHtml = await page.content().catch(() => '');
      lastText = await page.evaluate(() => document.body?.innerText || '').catch(() => '');

      const parsed = parseUsageText(lastText);
      if (parsed.session_used != null || parsed.week_used != null) {
        return {
          ok: true,
          source: url,
          data: parsed,
          fetched_at: new Date().toISOString(),
        };
      }

      // Try JSON responses collected so far before moving to the next URL.
      for (const entry of capturedJson) {
        const fromJson = parseUsageJson(entry.body);
        if (fromJson) {
          return {
            ok: true,
            source: `${entry.url} (xhr)`,
            data: fromJson,
            fetched_at: new Date().toISOString(),
          };
        }
      }
    }

    // Nothing parsed — dump debug artifacts and return an error.
    try {
      fs.writeFileSync(config.debugHtmlFile, lastHtml || '');
    } catch (_) {}

    return {
      ok: false,
      error: 'Could not parse usage data from any Claude page. '
        + 'Inspect server/last-page.html and adjust server/parser.js',
      fetched_at: new Date().toISOString(),
    };
  } finally {
    await browser.close().catch(() => {});
  }
}

module.exports = { scrapeOnce, launch };
