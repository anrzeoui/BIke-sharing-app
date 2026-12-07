/// A docking station. Built from Firestore data that the data layer has
/// already normalised (GeoPoint -> latitude/longitude doubles).
class Station {
  const Station({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.availableCount,
    required this.capacity,
    required this.enabled,
  });

  factory Station.fromMap(String id, Map<String, Object?> data) => Station(
        id: id,
        name: (data['name'] as String?) ?? id,
        latitude: (data['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (data['longitude'] as num?)?.toDouble() ?? 0,
        availableCount: (data['availableCount'] as num?)?.toInt() ?? 0,
        capacity: (data['capacity'] as num?)?.toInt() ?? 0,
        enabled: data['enabled'] == true,
      );

  final String id;
  final String name;
  final double latitude;
  final double longitude;
  final int availableCount;
  final int capacity;
  final bool enabled;

  /// A bike can be returned here only if there is a free dock.
  bool get hasFreeDock => enabled && availableCount < capacity;
}
