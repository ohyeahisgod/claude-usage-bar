const fs = require('fs');
const config = require('./config');

let current = {
  ok: false,
  data: null,
  error: 'No data yet — scraper has not run.',
  fetched_at: null,
  source: null,
};

function loadFromDisk() {
  try {
    const raw = fs.readFileSync(config.cacheFile, 'utf8');
    const parsed = JSON.parse(raw);
    if (parsed && typeof parsed === 'object') current = parsed;
  } catch (_) {
    // no cache yet — fine
  }
}

function saveToDisk() {
  try {
    fs.writeFileSync(config.cacheFile, JSON.stringify(current, null, 2));
  } catch (err) {
    console.error('[state] failed to persist cache:', err.message);
  }
}

function set(next) {
  current = { ...current, ...next };
  saveToDisk();
}

function get() {
  return current;
}

module.exports = { loadFromDisk, saveToDisk, set, get };
