class UserProfile {
  const UserProfile({
    required this.uid,
    required this.fullName,
    required this.email,
    this.phone = '',
    this.activeRentalId,
    this.unpaidRentalId,
  });

  factory UserProfile.fromMap(String uid, Map<String, Object?> data) =>
      UserProfile(
        uid: uid,
        fullName: (data['fullName'] as String?) ?? '',
        email: (data['email'] as String?) ?? '',
        phone: (data['phone'] as String?) ?? '',
        activeRentalId: data['activeRentalId'] as String?,
        unpaidRentalId: data['unpaidRentalId'] as String?,
      );

  final String uid;
  final String fullName;
  final String email;
  final String phone;
  final String? activeRentalId;
  final String? unpaidRentalId;

  /// Initials for the avatar, e.g. "Ө. Анар" -> "ӨА".
  String get initials {
    final parts =
        fullName.split(RegExp(r'[\s.]+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p.characters.first).join().toUpperCase();
  }
}

extension on String {
  Iterable<String> get characters => runes.map(String.fromCharCode);
}
