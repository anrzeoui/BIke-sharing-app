enum BikeStatus {
  available('available', 'Сул'),
  inUse('in_use', 'Ашиглагдаж буй'),
  maintenance('maintenance', 'Засварт');

  const BikeStatus(this.value, this.label);

  final String value;
  final String label;

  static BikeStatus parse(Object? value) => BikeStatus.values.firstWhere(
        (s) => s.value == value,
        orElse: () => BikeStatus.maintenance,
      );
}

class Bike {
  const Bike({required this.id, required this.status, this.stationId});

  factory Bike.fromMap(String id, Map<String, Object?> data) => Bike(
        id: id,
        status: BikeStatus.parse(data['status']),
        stationId: data['stationId'] as String?,
      );

  final String id;
  final BikeStatus status;

  /// `null` while the bike is being ridden.
  final String? stationId;
}
