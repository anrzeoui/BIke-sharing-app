// Pure input and dock rules shared by the callable functions.
// No firebase dependency, so `node --test` covers it without `npm ci`.
const ID_PATTERN = /^[A-Za-z0-9_-]{1,80}$/;

function isId(value) {
  return typeof value === 'string' && ID_PATTERN.test(value);
}

function isNumberIn(value, min, max) {
  return typeof value === 'number' && Number.isFinite(value) && value >= min && value <= max;
}

/** Trimmed name when it is 2–60 characters, otherwise null. */
function cleanName(value) {
  const name = typeof value === 'string' ? value.trim() : '';
  return name.length >= 2 && name.length <= 60 ? name : null;
}

// Every docked bike takes a dock, whatever its status. Bikes in maintenance
// are not part of availableCount, so the dock check counts the bikes instead.
function hasFreeDock(station, dockedBikes) {
  return Boolean(station) && station.enabled === true &&
    Number.isInteger(station.capacity) && dockedBikes < station.capacity;
}

// A payment intent that can still be confirmed may be reused; anything else
// (canceled, already succeeded, or a different amount) needs a new one.
function canReuseIntent(intent, amountCents) {
  return Boolean(intent) && intent.amount === amountCents &&
    ['requires_payment_method', 'requires_confirmation', 'requires_action']
      .includes(intent.status);
}

module.exports = {ID_PATTERN, isId, isNumberIn, cleanName, hasFreeDock, canReuseIntent};
