/// Form validation rules.
///
/// The password rule is the one the team reviewed in Lab 12 (`lab12/login.py`):
/// 8+ characters with an upper-case letter, a lower-case letter and a digit.
/// Upper/lower case is checked with Unicode, so Cyrillic letters count.
/// Each validator returns `null` when the value is valid and a Mongolian error
/// message otherwise, which is the contract `TextFormField.validator` expects.
library;

const minPasswordLength = 8;
final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
final _digit = RegExp('[0-9]');
final _phone = RegExp(r'^[0-9]{8}$');
final _bikeQr = RegExp(r'^bike:([A-Za-z0-9_-]{1,80})$');
final _docId = RegExp(r'^[A-Za-z0-9_-]{1,80}$');

String? validateEmail(String? value) {
  final email = (value ?? '').trim();
  if (email.isEmpty) return 'Имэйлээ оруулна уу';
  return _email.hasMatch(email) ? null : 'Имэйл буруу байна';
}

bool _hasUpper(String s) => s.runes.any((r) {
      final c = String.fromCharCode(r);
      return c != c.toLowerCase() && c == c.toUpperCase();
    });

bool _hasLower(String s) => s.runes.any((r) {
      final c = String.fromCharCode(r);
      return c != c.toUpperCase() && c == c.toLowerCase();
    });

/// Strict rule for new accounts.
String? validateNewPassword(String? value) {
  final password = value ?? '';
  if (password.length < minPasswordLength) {
    return '$minPasswordLength-аас дээш тэмдэгт оруулна уу';
  }
  if (!_hasUpper(password)) return 'Дор хаяж 1 том үсэг оруулна уу';
  if (!_hasLower(password)) return 'Дор хаяж 1 жижиг үсэг оруулна уу';
  if (!_digit.hasMatch(password)) return 'Дор хаяж 1 тоо оруулна уу';
  return null;
}

/// Sign-in only checks presence: older accounts predate the strict rule.
String? validateExistingPassword(String? value) =>
    (value ?? '').isEmpty ? 'Нууц үгээ оруулна уу' : null;

String? validateFullName(String? value) {
  final name = (value ?? '').trim();
  if (name.isEmpty) return 'Нэрээ оруулна уу';
  if (name.length < 2 || name.length > 60) return 'Нэр 2–60 тэмдэгт байна';
  return null;
}

/// Optional Mongolian mobile number: empty, or exactly 8 digits.
String? validatePhone(String? value) {
  final phone = (value ?? '').trim();
  if (phone.isEmpty) return null;
  return _phone.hasMatch(phone) ? null : 'Утасны дугаар 8 оронтой байна';
}

/// Station and bike ids must be valid Firestore ids accepted by the backend.
String? validateDocId(String? value) => _docId.hasMatch((value ?? '').trim())
    ? null
    : 'Зөвхөн латин үсэг, тоо, _ эсвэл - (1–80)';

String? validateLatitude(String? value) =>
    _inRange(value, -90, 90, 'Өргөрөг -90…90 байна');

String? validateLongitude(String? value) =>
    _inRange(value, -180, 180, 'Уртраг -180…180 байна');

String? validateCapacity(String? value) {
  final n = int.tryParse((value ?? '').trim());
  if (n == null || n < 1 || n > 200) return 'Багтаамж 1–200 байна';
  return null;
}

String? _inRange(String? value, double min, double max, String message) {
  final n = double.tryParse((value ?? '').trim());
  if (n == null || n < min || n > max) return message;
  return null;
}

/// Extracts the bike id from a QR payload such as `bike:BK001`.
String? parseBikeQr(String code) => _bikeQr.firstMatch(code.trim())?.group(1);
