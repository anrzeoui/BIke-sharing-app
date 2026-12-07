// Lab 12: the password rule reviewed with AI in lab12/login.py, now in Dart.
// The cases mirror lab12/test_login.py.
import 'package:bike_sharing_flutter/domain/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('validateNewPassword (Lab 12 rule)', () {
    test('accepts upper + lower + digit, 8+ chars', () {
      expect(validateNewPassword('Passw0rd'), isNull);
    });

    test('accepts exactly 8 characters (boundary)', () {
      expect(validateNewPassword('Abcdef12'), isNull);
    });

    test('rejects 7 characters (boundary)', () {
      expect(validateNewPassword('Abcde12'), contains('8'));
    });

    test('requires an upper-case letter', () {
      expect(validateNewPassword('password1'), contains('том'));
    });

    test('requires a lower-case letter', () {
      expect(validateNewPassword('PASSWORD1'), contains('жижиг'));
    });

    test('requires a digit', () {
      expect(validateNewPassword('Password'), contains('тоо'));
    });

    test('counts Cyrillic letters for case (Unicode)', () {
      expect(validateNewPassword('Нууцүг12'), isNull);
    });

    test('null is treated as empty', () {
      expect(validateNewPassword(null), isNotNull);
    });
  });

  group('other validators', () {
    test('email', () {
      expect(validateEmail('anar@must.edu.mn'), isNull);
      expect(validateEmail('  anar@must.edu.mn  '), isNull);
      expect(validateEmail('anar@'), isNotNull);
      expect(validateEmail(''), 'Имэйлээ оруулна уу');
    });

    test('existing password only needs to be present', () {
      expect(validateExistingPassword('abc'), isNull);
      expect(validateExistingPassword(''), isNotNull);
    });

    test('full name length 2..60', () {
      expect(validateFullName('Ө. Анар'), isNull);
      expect(validateFullName('А'), isNotNull);
      expect(validateFullName('a' * 61), isNotNull);
    });

    test('phone is optional but must be 8 digits', () {
      expect(validatePhone(''), isNull);
      expect(validatePhone('99112233'), isNull);
      expect(validatePhone('9911223'), isNotNull);
      expect(validatePhone('9911-2233'), isNotNull);
    });

    test('station/bike ids follow backend rules', () {
      expect(validateDocId('BK_001-a'), isNull);
      expect(validateDocId('BK 001'), isNotNull);
      expect(validateDocId('a' * 81), isNotNull);
    });

    test('coordinates and capacity ranges', () {
      expect(validateLatitude('47.9'), isNull);
      expect(validateLatitude('91'), isNotNull);
      expect(validateLongitude('-180'), isNull);
      expect(validateLongitude('abc'), isNotNull);
      expect(validateCapacity('10'), isNull);
      expect(validateCapacity('0'), isNotNull);
      expect(validateCapacity('201'), isNotNull);
    });
  });

  group('parseBikeQr', () {
    test('extracts the bike id', () {
      expect(parseBikeQr('bike:BK001'), 'BK001');
      expect(parseBikeQr(' bike:BK001 '), 'BK001');
    });

    test('rejects other payloads', () {
      expect(parseBikeQr('https://evil.example'), isNull);
      expect(parseBikeQr('bike:'), isNull);
      expect(parseBikeQr('bike:../users'), isNull);
    });
  });
}
