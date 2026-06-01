/**
 * One-time login helper.
 *
 *   npm run login
 *
 * Opens a visible Chromium window pointed at Claude. You log in manually
 * (Google, email, whatever). Once you see the main Claude UI, close the
 * window — your session cookies are saved in `server/user-data/` and the
 * headless scraper will reuse them on the next run.
 */
const { launch } = require('./scraper');

(async () => {
  console.log('[login] launching browser — log in to Claude, then close the window.');
  const browser = await launch({ headless: false });
  const [page] = await browser.pages();
  await page.goto('https://claude.ai/login', { waitUntil: 'domcontentloaded' }).catch(() => {});
  // Wait until the user closes the window.
  browser.on('disconnected', () => {
    console.log('[login] browser closed. Session saved.');
    process.exit(0);
  });
})();
