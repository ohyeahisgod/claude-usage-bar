/**
 * One-shot scrape for debugging.
 *
 *   npm run scrape:once
 *
 * Prints the parsed result (or error) to stdout and exits. Useful for
 * iterating on parser.js without running the whole API.
 */
const { scrapeOnce } = require('./scraper');

(async () => {
  const result = await scrapeOnce();
  console.log(JSON.stringify(result, null, 2));
  process.exit(result.ok ? 0 : 1);
})();
