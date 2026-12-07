// node --test test/  (no dependencies needed)
const test = require('node:test');
const assert = require('node:assert/strict');
const {billableMinutes, costForMinutes} = require('../pricing');

test('every started minute is billed', () => {
  assert.equal(billableMinutes(61000), 2);
  assert.equal(billableMinutes(120000), 2);
});

test('a ride is at least one minute', () => {
  assert.equal(billableMinutes(0), 1);
});

test('negative elapsed time is rejected', () => {
  assert.throws(() => billableMinutes(-1), RangeError);
});

test('cost is minutes times rate with a minimum', () => {
  assert.equal(costForMinutes(10), 500);
  assert.equal(costForMinutes(0), 50);
});

test('discount applies and is bounded', () => {
  assert.equal(costForMinutes(10, {discountPercent: 20}), 400);
  assert.throws(() => costForMinutes(10, {discountPercent: 120}), RangeError);
});

test('matches the Dart implementation for a long ride', () => {
  // lib/domain/pricing.dart: PricingPolicy.standard.costForMinutes(600) == 30000
  assert.equal(costForMinutes(600), 30000);
});
