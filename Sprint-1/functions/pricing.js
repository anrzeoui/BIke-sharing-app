// Rental pricing, shared by finishRental. Mirrors lib/domain/pricing.dart:
// every started minute is billed, at least 1 minute, at least MINIMUM_CENTS.
const RATE_PER_MINUTE_CENTS = 50;
const MINIMUM_CENTS = 50;

function billableMinutes(elapsedMs) {
  if (!Number.isFinite(elapsedMs) || elapsedMs < 0) {
    throw new RangeError('elapsedMs must be a non-negative number');
  }
  return Math.max(1, Math.ceil(elapsedMs / 60000));
}

function costForMinutes(minutes, {rate = RATE_PER_MINUTE_CENTS,
  minimum = MINIMUM_CENTS, discountPercent = 0} = {}) {
  if (!Number.isInteger(minutes) || minutes < 0) {
    throw new RangeError('minutes must be a non-negative integer');
  }
  if (discountPercent < 0 || discountPercent > 100) {
    throw new RangeError('discountPercent must be between 0 and 100');
  }
  const discounted = Math.round(minutes * rate * (100 - discountPercent) / 100);
  return Math.max(minimum, discounted);
}

module.exports = {RATE_PER_MINUTE_CENTS, MINIMUM_CENTS, billableMinutes, costForMinutes};
