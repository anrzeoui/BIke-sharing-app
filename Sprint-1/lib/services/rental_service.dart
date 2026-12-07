import '../data/repositories.dart';
import '../models/rental.dart';

/// Totals for the history and profile screens.
class RideSummary {
  const RideSummary({
    required this.rides,
    required this.minutes,
    required this.paidCents,
    required this.unpaidCents,
  });

  static const empty = RideSummary(
    rides: 0,
    minutes: 0,
    paidCents: 0,
    unpaidCents: 0,
  );

  final int rides;
  final int minutes;
  final int paidCents;
  final int unpaidCents;
}

/// Business rules around a rental that sit between screens and repositories.
class RentalService {
  RentalService(this._rentals, this._payments);

  final RentalRepository _rentals;
  final PaymentGateway _payments;

  /// Newest first; rides without a start time (just created) go on top.
  static List<Rental> history(List<Rental> rentals) {
    final sorted = [...rentals];
    sorted.sort((a, b) {
      final x = a.startedAt, y = b.startedAt;
      if (x == null) return -1;
      if (y == null) return 1;
      return y.compareTo(x);
    });
    return sorted;
  }

  static Rental? active(List<Rental> rentals) =>
      rentals.where((r) => r.isActive).firstOrNull;

  static Rental? unpaid(List<Rental> rentals) =>
      rentals.where((r) => r.isUnpaid).firstOrNull;

  /// Totals over finished rides only; an active ride has no final price yet.
  static RideSummary summarize(List<Rental> rentals) {
    var rides = 0, minutes = 0, paid = 0, unpaid = 0;
    for (final r in rentals) {
      if (r.isActive) continue;
      rides++;
      minutes += r.minutes ?? 0;
      final amount = r.amountCents ?? 0;
      if (r.status == RentalStatus.paid) {
        paid += amount;
      } else {
        unpaid += amount;
      }
    }
    return RideSummary(
      rides: rides,
      minutes: minutes,
      paidCents: paid,
      unpaidCents: unpaid,
    );
  }

  Future<String> start(String bikeId) => _rentals.startRental(bikeId);

  Future<FinishResult> finish(String stationId) =>
      _rentals.finishRental(stationId);

  /// Asks the server for a payment intent, then shows the payment sheet.
  /// The rental becomes `paid` when Stripe's webhook confirms the charge.
  Future<void> pay(String rentalId) async {
    if (!_payments.isConfigured) {
      throw const AppException(
        'Stripe түлхүүр тохируулаагүй (STRIPE_PUBLISHABLE_KEY).',
      );
    }
    final secret = await _rentals.createPayment(rentalId);
    await _payments.pay(secret);
  }
}
