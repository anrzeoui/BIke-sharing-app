const test = require('node:test');
const assert = require('node:assert/strict');
const {isId, isNumberIn, cleanName, hasFreeDock, canReuseIntent} = require('../validation');

test('ids accept Firestore-safe codes only', () => {
  assert.equal(isId('BK001'), true);
  assert.equal(isId('a'.repeat(80)), true);
  assert.equal(isId('a'.repeat(81)), false);
  assert.equal(isId(''), false);
  assert.equal(isId('bikes/BK001'), false);
  assert.equal(isId(42), false);
});

test('numbers must be finite and inside the range', () => {
  assert.equal(isNumberIn(90, -90, 90), true);
  assert.equal(isNumberIn(90.1, -90, 90), false);
  assert.equal(isNumberIn(Number.NaN, -90, 90), false);
  assert.equal(isNumberIn('10', 1, 200), false);
});

test('names are trimmed and limited to 2–60 characters', () => {
  assert.equal(cleanName('  Сүхбаатар  '), 'Сүхбаатар');
  assert.equal(cleanName('A'), null);
  assert.equal(cleanName('x'.repeat(61)), null);
  assert.equal(cleanName(null), null);
});

test('maintenance bikes still occupy a dock', () => {
  const station = {enabled: true, capacity: 2, availableCount: 1};
  // One available + one in maintenance: availableCount says 1, docks are full.
  assert.equal(hasFreeDock(station, 2), false);
  assert.equal(hasFreeDock(station, 1), true);
  assert.equal(hasFreeDock({...station, enabled: false}, 0), false);
  assert.equal(hasFreeDock(undefined, 0), false);
});

test('only an open intent with the same amount is reused', () => {
  assert.equal(canReuseIntent({amount: 600, status: 'requires_payment_method'}, 600), true);
  assert.equal(canReuseIntent({amount: 600, status: 'succeeded'}, 600), false);
  assert.equal(canReuseIntent({amount: 600, status: 'canceled'}, 600), false);
  assert.equal(canReuseIntent({amount: 500, status: 'requires_payment_method'}, 600), false);
  assert.equal(canReuseIntent(null, 600), false);
});
