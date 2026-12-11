import 'package:bike_sharing_flutter/data/firebase_repositories.dart';
import 'package:bike_sharing_flutter/data/repositories.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

String messageFor(Object error) => friendlyError(error).message;

void main() {
  group('Cloud Functions errors', () {
    test('our own business errors are shown as written', () {
      final error = FirebaseFunctionsException(
        code: 'failed-precondition',
        message: 'Дугуй сул биш байна.',
      );
      expect(messageFor(error), 'Дугуй сул биш байна.');
    });

    test('infrastructure errors never leak raw text', () {
      final internal = FirebaseFunctionsException(
        code: 'internal',
        message: 'INTERNAL',
      );
      final offline = FirebaseFunctionsException(
        code: 'unavailable',
        message: 'UNAVAILABLE',
      );
      expect(messageFor(internal), isNot(contains('INTERNAL')));
      expect(messageFor(offline), contains('Интернэт'));
    });
  });

  test('wrong credentials get one message, whatever the code', () {
    for (final code in [
      'invalid-credential',
      'wrong-password',
      'user-not-found'
    ]) {
      expect(
        messageFor(FirebaseAuthException(code: code)),
        'Имэйл эсвэл нууц үг буруу байна.',
      );
    }
  });

  test('Firestore permission and offline errors are explained', () {
    expect(
      messageFor(
          FirebaseException(plugin: 'cloud_firestore', code: 'unavailable')),
      contains('Интернэт'),
    );
    expect(
      messageFor(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      ),
      contains('эрхгүй'),
    );
  });

  test('unknown errors get a generic message, app errors pass through', () {
    expect(messageFor(StateError('boom')), unexpectedErrorMessage);
    expect(messageFor(const AppException('Тест')), 'Тест');
    expect(messageFor(const PaymentCancelled()), 'Төлбөрийг цуцаллаа.');
  });
}
