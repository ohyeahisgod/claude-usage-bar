const express = require('express');

const config = require('./config');
const state = require('./state');
const { scrapeOnce } = require('./scraper');

let scrapeInFlight = null;
let lastScrapeAt = 0;

function shapeResponse(s) {
  if (s.ok && s.data) {
    return {
      ok: true,
      product: 'Claude',
      session_used: s.data.session_used,
      session_left: s.data.session_left,
      session_reset_in: s.data.session_reset_in,
      week_used: s.data.week_used,
      week_left: s.data.week_left,
      week_reset_in: s.data.week_reset_in,
      fetched_at: s.fetched_at,
      source: s.source || null,
    };
  }
  return {
    ok: false,
    error: s.error || 'unknown error',
    fetched_at: s.fetched_at,
  };
}

async function runScrape({ reason }) {
  if (scrapeInFlight) return scrapeInFlight;
  console.log(`[scrape] starting (${reason})`);
  scrapeInFlight = (async () => {
    try {
      const result = await scrapeOnce();
      lastScrapeAt = Date.now();
      if (result.ok) {
        state.set({
          ok: true,
          data: result.data,
          fetched_at: result.fetched_at,
          source: result.source,
          error: null,
        });
        console.log(`[scrape] ok — session_used=${result.data.session_used} week_used=${result.data.week_used}`);
      } else {
        state.set({
          ok: false,
          error: result.error,
          fetched_at: result.fetched_at,
        });
        console.log(`[scrape] failed — ${result.error}`);
      }
      return result;
    } catch (err) {
      lastScrapeAt = Date.now();
      const msg = err && err.message ? err.message : String(err);
      state.set({
        ok: false,
        error: msg,
        fetched_at: new Date().toISOString(),
      });
      console.log(`[scrape] threw — ${msg}`);
      return { ok: false, error: msg };
    } finally {
      scrapeInFlight = null;
    }
  })();
  return scrapeInFlight;
}

function start() {
  state.loadFromDisk();

  const app = express();

  app.get('/health', (_req, res) => {
    res.json({ ok: true, product: 'Claude', uptime_s: Math.round(process.uptime()) });
  });

  app.get('/usage', (_req, res) => {
    if (process.env.FAKE_MODE === '1') {
      return res.json({
        ok: true,
        product: 'Claude',
        session_used: 28, session_left: 72, session_reset_in: '3h',
        week_used: 32, week_left: 68, week_reset_in: 'Sat 12:59 PM',
        fetched_at: new Date().toISOString(), source: 'fake',
      });
    }
    res.json(shapeResponse(state.get()));
  });

  app.post('/refresh', async (_req, res) => {
    if (process.env.FAKE_MODE === '1') {
      return res.json({
        ok: true,
        product: 'Claude',
        session_used: 28, session_left: 72, session_reset_in: '3h',
        week_used: 32, week_left: 68, week_reset_in: 'Sat 12:59 PM',
        fetched_at: new Date().toISOString(), source: 'fake',
      });
    }
    // Debounce: don't slam Claude if someone clicks refresh repeatedly.
    if (Date.now() - lastScrapeAt < 10_000 && state.get().ok) {
      return res.json({ ok: true, debounced: true, ...shapeResponse(state.get()) });
    }
    await runScrape({ reason: 'manual' });
    res.json(shapeResponse(state.get()));
  });

  // Dev helper — lets the mac app work without Puppeteer by piping in fake data.
  app.get('/usage/fake', (_req, res) => {
    res.json({
      ok: true,
      product: 'Claude',
      session_used: 28,
      session_left: 72,
      session_reset_in: '3h',
      week_used: 32,
      week_left: 68,
      week_reset_in: 'Sat 12:59 PM',
      fetched_at: new Date().toISOString(),
      source: 'fake',
    });
  });

  app.listen(config.port, '127.0.0.1', () => {
    console.log(`[api] listening on http://127.0.0.1:${config.port}`);
    console.log('[api] target=claude');
    console.log(`[api] GET  /usage        — latest cached usage`);
    console.log(`[api] POST /refresh      — force a scrape`);
    console.log(`[api] GET  /usage/fake   — fake data for UI testing`);
  });

  if (process.env.FAKE_MODE === '1') {
    console.log('[api] FAKE_MODE=1 — /usage returns fake data, scraper disabled.');
    return;
  }

  // Kick off an initial scrape + schedule periodic refresh.
  runScrape({ reason: 'startup' });
  setInterval(() => runScrape({ reason: 'interval' }), config.refreshIntervalMs);
}

if (require.main === module) start();

module.exports = { start, runScrape };
