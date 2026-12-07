import '../domain/pricing.dart';

enum RentalStatus {
  active('active', 'Идэвхтэй'),
  paymentPending('payment_pending', 'Төлбөр хүлээгдэж буй'),
  paid('paid', 'Төлөгдсөн');

  const RentalStatus(this.value, this.label);

  final String value;
  final String label;

  static RentalStatus parse(Object? value) => RentalStatus.values.firstWhere(
        (s) => s.value == value,
        orElse: () => RentalStatus.paymentPending,
      );
}

/// One ride, from `startRental` to payment.
class Rental {
  const Rental({
    required this.id,
    required this.userId,
    required this.bikeId,
    required this.status,
    this.startStationId,
    this.endStationId,
    this.startedAt,
    this.endedAt,
    this.minutes,
    this.amountCents,
  });

  factory Rental.fromMap(String id, Map<String, Object?> data) => Rental(
        id: id,
        userId: (data['userId'] as String?) ?? '',
        bikeId: (data['bikeId'] as String?) ?? '',
        status: RentalStatus.parse(data['status']),
        startStationId: data['startStationId'] as String?,
        endStationId: data['endStationId'] as String?,
        startedAt: data['startedAt'] as DateTime?,
        endedAt: data['endedAt'] as DateTime?,
        minutes: (data['minutes'] as num?)?.toInt(),
        amountCents: (data['amountCents'] as num?)?.toInt(),
      );

  final String id;
  final String userId;
  final String bikeId;
  final RentalStatus status;
  final String? startStationId;
  final String? endStationId;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final int? minutes;
  final int? amountCents;

  bool get isActive => status == RentalStatus.active;
  bool get isUnpaid => status == RentalStatus.paymentPending;

  /// Time ridden so far (active) or in total (finished).
  Duration elapsed(DateTime now) {
    final start = startedAt;
    if (start == null) return Duration.zero;
    final end = endedAt ?? now;
    final d = end.difference(start);
    return d.isNegative ? Duration.zero : d;
  }

  /// The charged amount once finished, otherwise a live estimate.
  int costCents(DateTime now,
          {PricingPolicy policy = PricingPolicy.standard}) =>
      amountCents ?? policy.costFor(elapsed(now));
}
