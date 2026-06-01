/**
 * parser.js
 *
 * Given the text content of Claude's usage page, try to extract:
 *   session_used %, session_reset_in, week_used %, week_reset_in
 *
 * The UI moves around, so we use multiple strategies in order:
 *   1. Labelled text blocks ("Current session", "This week"...)
 *   2. Regex patterns over the full page text
 *   3. Any visible JSON blobs (some Next.js pages inline state)
 *
 * We never throw — we return whatever we managed to extract, with the
 * missing fields left as null. Callers decide what to do with nulls.
 */

// --- tiny helpers ---------------------------------------------------------

const pct = (n) => {
  if (n == null || Number.isNaN(n)) return null;
  const v = Math.max(0, Math.min(100, Math.round(Number(n))));
  return v;
};

const cleanSpace = (s) => (s || '').replace(/\s+/g, ' ').trim();

// "3h", "3 h 20 m", "2 hours 15 minutes", "45 minutes"
function normaliseDuration(raw) {
  if (!raw) return null;
  const s = raw.toLowerCase();

  const h = s.match(/(\d+)\s*(?:h|hr|hrs|hour|hours)/);
  const m = s.match(/(\d+)\s*(?:m|min|mins|minute|minutes)/);
  const d = s.match(/(\d+)\s*(?:d|day|days)/);

  const parts = [];
  if (d) parts.push(`${Number(d[1])}d`);
  if (h) parts.push(`${Number(h[1])}h`);
  if (m && !d) parts.push(`${Number(m[1])}m`);
  if (parts.length) return parts.join(' ');

  // "in 3 hours" / "3 hours" fallback — rescue just the first hour number
  const bare = s.match(/(\d+)\s*hours?/);
  if (bare) return `${Number(bare[1])}h`;
  return null;
}

// "Saturday 12:59 PM", "Sat, Nov 2 at 1:00 PM"
function normaliseClockReset(raw) {
  if (!raw) return null;
  return cleanSpace(raw)
    .replace(/\s+at\s+/i, ' ')    // word-bounded: won't eat the "at" inside "Saturday"
    .replace(/,/g, '')
    .slice(0, 40);
}

// --- strategy 1: labelled sections ---------------------------------------

// The page typically has two "cards" with headings like:
//   "Current 5-hour session"   "This week"
// each containing a progress bar + "%" + "Resets in …" or "Resets on …"
function extractFromSections(text) {
  const result = {
    session_used: null,
    session_reset_in: null,
    week_used: null,
    week_reset_in: null,
  };

  const sessionHeadRe = /(current\s+session|5[- ]hour\s+session|session\s+usage|hourly\s+limit)/i;
  const weekHeadRe = /(this\s+week|weekly\s+limit|weekly\s+usage|week\s+usage|weekly\b)/i;

  const sessionIdx = text.search(sessionHeadRe);
  const weekIdx = text.search(weekHeadRe);

  const grabAfter = (idx, len = 260) => {
    if (idx < 0) return '';
    return text.slice(idx, idx + len);
  };

  const parseBlock = (block) => {
    if (!block) return { used: null, reset: null };

    // First "NN%" in the block is the usage percent.
    const pm = block.match(/(\d{1,3})\s*%/);
    const used = pm ? pct(Number(pm[1])) : null;

    // "Resets in 3h 20m" / "Resets in about 3 hours"
    let reset = null;
    const resetIn = block.match(/resets?\s+in\s+([^.\n|]+?)(?=\.|\||resets|\n|$)/i);
    if (resetIn) reset = normaliseDuration(resetIn[1]);

    if (!reset) {
      // "Resets on Saturday 12:59 PM"
      const resetOn = block.match(/resets?\s+(?:on|at)\s+([^.\n|]+?)(?=\.|\||resets|\n|$)/i);
      if (resetOn) reset = normaliseClockReset(resetOn[1]);
    }
    return { used, reset };
  };

  // Careful: if week heading comes after session heading, the session block
  // should stop where the weekly block starts.
  let sessionBlock = grabAfter(sessionIdx);
  let weekBlock = grabAfter(weekIdx);
  if (sessionIdx >= 0 && weekIdx > sessionIdx) {
    sessionBlock = text.slice(sessionIdx, weekIdx);
  }

  const s = parseBlock(sessionBlock);
  const w = parseBlock(weekBlock);

  result.session_used = s.used;
  result.session_reset_in = s.reset;
  result.week_used = w.used;
  result.week_reset_in = w.reset;

  return result;
}

// --- strategy 2: whole-page regex -----------------------------------------

function extractFromWholeText(text) {
  const result = {
    session_used: null,
    session_reset_in: null,
    week_used: null,
    week_reset_in: null,
  };

  // e.g. "You've used 28% of your current session"
  const sUsed = text.match(/(\d{1,3})\s*%\s*of\s*(?:your\s+)?(?:current\s+)?session/i);
  if (sUsed) result.session_used = pct(Number(sUsed[1]));

  const wUsed = text.match(/(\d{1,3})\s*%\s*of\s*(?:your\s+)?weekly/i);
  if (wUsed) result.week_used = pct(Number(wUsed[1]));

  const sReset = text.match(/session[^.]*?resets?\s+in\s+([^.\n|]+)/i);
  if (sReset) result.session_reset_in = normaliseDuration(sReset[1]);

  const wReset = text.match(/week(?:ly)?[^.]*?resets?\s+(?:on|at|in)\s+([^.\n|]+)/i);
  if (wReset) {
    const maybeDur = normaliseDuration(wReset[1]);
    result.week_reset_in = maybeDur || normaliseClockReset(wReset[1]);
  }

  return result;
}

// --- strategy 3: merge + fill the holes ----------------------------------

function merge(primary, secondary) {
  const out = { ...primary };
  for (const k of Object.keys(out)) {
    if (out[k] == null && secondary[k] != null) out[k] = secondary[k];
  }
  return out;
}

/**
 * Parse raw text (usually document.body.innerText) into a usage object.
 */
function parseUsageText(rawText) {
  const text = cleanSpace(rawText || '');
  const byBlock = extractFromSections(text);
  const byRegex = extractFromWholeText(text);
  const merged = merge(byBlock, byRegex);

  // Derive left% from used% where we know it.
  const shape = (used) => (used == null ? null : pct(100 - used));
  return {
    session_used: merged.session_used,
    session_left: shape(merged.session_used),
    session_reset_in: merged.session_reset_in,
    week_used: merged.week_used,
    week_left: shape(merged.week_used),
    week_reset_in: merged.week_reset_in,
  };
}

/**
 * If Puppeteer captured a JSON response that looks like usage data,
 * try to pull numbers out of it as a last resort.
 */
function parseUsageJson(obj) {
  if (!obj || typeof obj !== 'object') return null;
  const out = {
    session_used: null,
    session_left: null,
    session_reset_in: null,
    week_used: null,
    week_left: null,
    week_reset_in: null,
  };

  const pick = (...candidates) => {
    for (const c of candidates) {
      if (c != null && !Number.isNaN(Number(c))) return Number(c);
    }
    return null;
  };

  const walk = (node) => {
    if (!node || typeof node !== 'object') return;
    for (const [k, v] of Object.entries(node)) {
      const key = k.toLowerCase();
      if (typeof v === 'number' || typeof v === 'string') {
        if (key.includes('session') && key.includes('used')) {
          out.session_used = pct(pick(v));
        } else if (key.includes('week') && key.includes('used')) {
          out.week_used = pct(pick(v));
        } else if (key.includes('session') && key.includes('reset')) {
          out.session_reset_in = normaliseDuration(String(v)) || normaliseClockReset(String(v));
        } else if (key.includes('week') && key.includes('reset')) {
          out.week_reset_in = normaliseDuration(String(v)) || normaliseClockReset(String(v));
        }
      } else if (v && typeof v === 'object') {
        walk(v);
      }
    }
  };

  walk(obj);
  if (out.session_used != null) out.session_left = pct(100 - out.session_used);
  if (out.week_used != null) out.week_left = pct(100 - out.week_used);

  const anything =
    out.session_used != null ||
    out.week_used != null ||
    out.session_reset_in ||
    out.week_reset_in;
  return anything ? out : null;
}

module.exports = {
  parseUsageText,
  parseUsageJson,
  normaliseDuration,
  normaliseClockReset,
};
