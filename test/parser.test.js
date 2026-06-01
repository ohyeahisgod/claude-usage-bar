const assert = require('assert');
const {
  normaliseDuration,
  parseUsageJson,
  parseUsageText,
} = require('../server/parser');

function testTextSections() {
  const usage = parseUsageText(`
    Current 5-hour session
    28%
    Resets in 3 hours

    This week
    32%
    Resets on Sat 12:59 PM
  `);

  assert.strictEqual(usage.session_used, 28);
  assert.strictEqual(usage.session_left, 72);
  assert.strictEqual(usage.session_reset_in, '3h');
  assert.strictEqual(usage.week_used, 32);
  assert.strictEqual(usage.week_left, 68);
  assert.strictEqual(usage.week_reset_in, 'Sat 12:59 PM');
}

function testWholePageFallback() {
  const usage = parseUsageText(`
    You have used 91% of your current session.
    Your session resets in 45 minutes.
  `);

  assert.strictEqual(usage.session_used, 91);
  assert.strictEqual(usage.session_left, 9);
  assert.strictEqual(usage.session_reset_in, '45m');
  assert.strictEqual(usage.week_used, null);
}

function testJsonFallback() {
  const usage = parseUsageJson({
    account: {
      sessionUsedPercent: 14,
      sessionResetText: '2 hours 15 minutes',
      weeklyUsedPercent: 44,
      weeklyResetText: 'Saturday at 1:00 PM',
    },
  });

  assert.strictEqual(usage.session_used, 14);
  assert.strictEqual(usage.session_left, 86);
  assert.strictEqual(usage.session_reset_in, '2h 15m');
  assert.strictEqual(usage.week_used, 44);
  assert.strictEqual(usage.week_left, 56);
  assert.strictEqual(usage.week_reset_in, 'Saturday 1:00 PM');
}

function testDurationNormalisation() {
  assert.strictEqual(normaliseDuration('1 day 2 hours 3 minutes'), '1d 2h');
  assert.strictEqual(normaliseDuration('0h 12m'), '0h 12m');
}

testTextSections();
testWholePageFallback();
testJsonFallback();
testDurationNormalisation();

console.log('parser tests passed');
