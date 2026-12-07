/// Rental pricing (Sprint 3), ported from Lab 10's `rental_calculator.py`.
///
/// The server (`functions/pricing.js`) is authoritative for the amount that is
/// charged; the app uses the same rules to show a live estimate during a ride.
/// Amounts are in cents to avoid floating-point rounding.
class PricingPolicy {
  const PricingPolicy({
    this.ratePerMinuteCents = 50,
    this.minimumCents = 50,
    this.discountPercent = 0,
  })  : assert(ratePerMinuteCents >= 0),
        assert(minimumCents >= 0);

  /// The tariff the backend charges today.
  static const standard = PricingPolicy();

  final int ratePerMinuteCents;
  final int minimumCents;
  final double discountPercent;

  /// Every started minute is billed, and a ride is at least one minute.
  static int billableMinutes(Duration elapsed) {
    if (elapsed.isNegative) {
      throw ArgumentError.value(elapsed, 'elapsed', 'cannot be negative');
    }
    final seconds = elapsed.inSeconds;
    final minutes = (seconds + 59) ~/ 60;
    return minutes < 1 ? 1 : minutes;
  }

  /// Price in cents for [minutes] of riding.
  int costForMinutes(int minutes) {
    if (minutes < 0) {
      throw ArgumentError.value(minutes, 'minutes', 'cannot be negative');
    }
    if (discountPercent < 0 || discountPercent > 100) {
      throw RangeError.range(discountPercent, 0, 100, 'discountPercent');
    }
    final raw = minutes * ratePerMinuteCents;
    final discounted = (raw * (100 - discountPercent) / 100).round();
    return discounted < minimumCents ? minimumCents : discounted;
  }

  /// Price in cents for a ride that has lasted [elapsed].
  int costFor(Duration elapsed) => costForMinutes(billableMinutes(elapsed));
}

/// `1250` -> `$12.50`.
String formatCents(int cents) {
  final sign = cents < 0 ? '-' : '';
  final abs = cents.abs();
  final whole = abs ~/ 100;
  final rest = (abs % 100).toString().padLeft(2, '0');
  return '$sign\$$whole.$rest';
}

/// `Duration(minutes: 75)` -> `1 ц 15 мин`.
String formatDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  if (hours == 0) return '${duration.inMinutes} мин';
  return '$hours ц $minutes мин';
}
