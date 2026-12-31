import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_stripe/flutter_stripe.dart';

import '../models/bike.dart';
import '../models/rental.dart';
import '../models/station.dart';
import '../models/user_profile.dart';
import '../services/error_reporter.dart';
import 'repositories.dart';

/// Converts Firestore types to plain Dart so models stay Firebase-free.
Map<String, Object?> normalize(Map<String, dynamic> data) => {
      for (final MapEntry(:key, :value) in data.entries)
        if (value is Timestamp)
          key: value.toDate()
        else if (value is GeoPoint) ...{
          'latitude': value.latitude,
          'longitude': value.longitude,
        } else
          key: value,
    };

/// Turns any Firebase/Stripe failure into a message that is safe to show.
/// Server messages from our own functions (`failed-precondition`, ...) are
/// already user-facing Mongolian text; infrastructure errors are not.
AppException friendlyError(Object error) => switch (error) {
      AppException() => error,
      StripeException(:final error) => AppException(
          error.code == FailureCode.Canceled
              ? 'Төлбөрийг цуцаллаа.'
              : 'Төлбөр амжилтгүй боллоо. Дахин оролдоно уу.',
        ),
      FirebaseFunctionsException(:final code, :final message) =>
        AppException(_functionsMessage(code, message)),
      FirebaseAuthException(:final code) => AppException(_authMessage(code)),
      FirebaseException(:final code) => AppException(_firebaseMessage(code)),
      _ => const AppException(unexpectedErrorMessage),
    };

const unexpectedErrorMessage = 'Алдаа гарлаа. Дахин оролдоно уу.';
const _offlineMessage = 'Интернэт холболтоо шалгаад дахин оролдоно уу.';

String _functionsMessage(String code, String? message) => switch (code) {
      'invalid-argument' ||
      'failed-precondition' ||
      'not-found' ||
      'already-exists' ||
      'permission-denied' ||
      'unauthenticated' when message != null && message.isNotEmpty =>
        message,
      'unavailable' || 'deadline-exceeded' => _offlineMessage,
      'resource-exhausted' => 'Сервер ачаалалтай байна. Түр хүлээнэ үү.',
      'unauthenticated' => 'Дахин нэвтэрнэ үү.',
      'permission-denied' => 'Энэ үйлдлийг хийх эрхгүй байна.',
      _ => 'Серверийн алдаа гарлаа. Дахин оролдоно уу.',
    };

String _firebaseMessage(String code) => switch (code) {
      'unavailable' || 'deadline-exceeded' => _offlineMessage,
      'permission-denied' => 'Энэ мэдээллийг харах эрхгүй байна.',
      'not-found' => 'Мэдээлэл олдсонгүй.',
      _ => unexpectedErrorMessage,
    };

String _authMessage(String code) => switch (code) {
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' ||
      'invalid-email' =>
        'Имэйл эсвэл нууц үг буруу байна.',
      'email-already-in-use' => 'Энэ имэйлээр бүртгэл үүссэн байна.',
      'weak-password' => 'Нууц үг хэт сул байна.',
      'user-disabled' => 'Энэ бүртгэл түдгэлзсэн байна.',
      'too-many-requests' => 'Олон удаа оролдлоо. Түр хүлээнэ үү.',
      'requires-recent-login' => 'Аюулгүй байдлын үүднээс дахин нэвтэрнэ үү.',
      'network-request-failed' => _offlineMessage,
      _ => 'Нэвтрэхэд алдаа гарлаа. Дахин оролдоно уу.',
    };

Future<T> _guard<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on AppException {
    rethrow;
  } catch (e, s) {
    // Business refusals (bike taken, station full) are expected; everything
    // else, even when it has a friendly message, is logged for diagnosis.
    if (!_isBusinessError(e)) {
      ErrorReporter.report(e, s, reason: 'Repository call failed');
    }
    throw friendlyError(e);
  }
}

bool _isBusinessError(Object error) => switch (error) {
      FirebaseFunctionsException(:final code) => const {
          'invalid-argument',
          'failed-precondition',
          'not-found',
          'already-exists',
        }.contains(code),
      FirebaseAuthException(:final code) => code != 'unknown' &&
          code != 'internal-error' &&
          code != 'network-request-failed',
      _ => false,
    };

/// Listener errors (offline, permission) reach the UI as [AppException].
extension _FriendlyStream<T> on Stream<T> {
  Stream<T> friendly() => transform(
        StreamTransformer<T, T>.fromHandlers(
          handleError: (error, stack, sink) {
            final friendly = friendlyError(error);
            if (friendly.message == unexpectedErrorMessage) {
              ErrorReporter.report(error, stack, reason: 'Listener failed');
            }
            sink.addError(friendly, stack);
          },
        ),
      );
}

Future<Map<String, Object?>> _callFunction(
  FirebaseFunctions functions,
  String name,
  Map<String, Object?> data,
) =>
    _guard(() async {
      final result = await functions
          .httpsCallable(
            name,
            options: HttpsCallableOptions(timeout: const Duration(seconds: 30)),
          )
          .call<Object?>(data);
      final value = result.data;
      return value is Map ? Map<String, Object?>.from(value) : const {};
    });

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth, this._db, this._functions);
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  /// Creates the profile if a previous registration stopped half-way
  /// (account created, profile write failed), so rentals still work.
  Future<void> _ensureProfile(User user, {String? fullName}) async {
    final ref = _db.collection('users').doc(user.uid);
    if ((await ref.get()).exists) return;
    final fallback = user.displayName ?? user.email?.split('@').first ?? '';
    var name = (fullName ?? fallback).trim();
    if (name.length < 2) name = 'Хэрэглэгч';
    if (name.length > 60) name = name.substring(0, 60);
    await ref.set({
      'fullName': name,
      'email': user.email,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Stream<String?> uidChanges() => _auth.authStateChanges().map((u) => u?.uid);

  @override
  String? get currentUid => _auth.currentUser?.uid;

  @override
  Future<void> signIn({required String email, required String password}) =>
      _guard(() async {
        final credential = await _auth.signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        final user = credential.user;
        if (user == null) return;
        try {
          await _ensureProfile(user);
        } catch (e, s) {
          // Signing in still works; rentals will report the missing profile.
          ErrorReporter.report(e, s, reason: 'Profile repair failed');
        }
      });

  @override
  Future<void> register({
    required String fullName,
    required String email,
    required String password,
  }) =>
      _guard(() async {
        final credential = await _auth.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        final user = credential.user!;
        try {
          await user.updateDisplayName(fullName.trim());
          await _ensureProfile(user, fullName: fullName);
        } catch (e, s) {
          // The account exists and is signed in; the next sign-in repairs
          // the profile, so do not report the registration as failed.
          ErrorReporter.report(e, s, reason: 'Profile creation failed');
        }
      });

  @override
  Future<void> sendPasswordReset(String email) =>
      _guard(() => _auth.sendPasswordResetEmail(email: email.trim()));

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<bool> isAdmin() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    try {
      final token = await user.getIdTokenResult(true);
      return token.claims?['admin'] == true;
    } on FirebaseException {
      return false;
    }
  }

  @override
  Future<void> deleteAccount() async {
    await _callFunction(_functions, 'deleteAccount', const {});
    // The account no longer exists; clear the local session.
    await _auth.signOut();
  }
}

class FirestoreProfileRepository implements ProfileRepository {
  FirestoreProfileRepository(this._db);
  final FirebaseFirestore _db;

  @override
  Stream<UserProfile?> watchProfile(String uid) => _db
      .collection('users')
      .doc(uid)
      .snapshots()
      .map((d) =>
          d.exists ? UserProfile.fromMap(d.id, normalize(d.data()!)) : null)
      .friendly();

  @override
  Future<void> updateProfile(
    String uid, {
    required String fullName,
    required String phone,
  }) =>
      _guard(
        () => _db.collection('users').doc(uid).update({
          'fullName': fullName.trim(),
          'phone': phone.trim(),
        }),
      );
}

class FirebaseFleetRepository implements FleetRepository {
  FirebaseFleetRepository(this._db, this._functions);
  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  List<Station> _stations(QuerySnapshot<Map<String, dynamic>> s) => [
        for (final d in s.docs) Station.fromMap(d.id, normalize(d.data())),
      ]..sort((a, b) => a.name.compareTo(b.name));

  List<Bike> _bikes(QuerySnapshot<Map<String, dynamic>> s) => [
        for (final d in s.docs) Bike.fromMap(d.id, normalize(d.data())),
      ]..sort((a, b) => a.id.compareTo(b.id));

  @override
  Stream<List<Station>> watchStations({bool includeDisabled = false}) {
    Query<Map<String, dynamic>> q = _db.collection('stations');
    if (!includeDisabled) q = q.where('enabled', isEqualTo: true);
    return q.snapshots().map(_stations).friendly();
  }

  @override
  Stream<List<Bike>> watchBikesAt(String stationId) => _db
      .collection('bikes')
      .where('stationId', isEqualTo: stationId)
      .snapshots()
      .map(_bikes)
      .friendly();

  @override
  Stream<List<Bike>> watchAllBikes() =>
      _db.collection('bikes').snapshots().map(_bikes).friendly();

  @override
  Future<List<Station>> stationsWithFreeDock() => _guard(() async {
        final s = await _db
            .collection('stations')
            .where('enabled', isEqualTo: true)
            .get();
        return _stations(s).where((st) => st.hasFreeDock).toList();
      });

  Future<Map<String, Object?>> _call(String name, Map<String, Object?> data) =>
      _callFunction(_functions, name, data);

  @override
  Future<void> setBikeStatus(String bikeId, BikeStatus status) =>
      _call('setBikeStatus', {'bikeId': bikeId, 'status': status.value});

  @override
  Future<void> addBike(String bikeId, String stationId) =>
      _call('addBike', {'bikeId': bikeId, 'stationId': stationId});

  @override
  Future<void> saveStation({
    required String id,
    required String name,
    required double latitude,
    required double longitude,
    required int capacity,
    required bool enabled,
  }) =>
      _call('saveStation', {
        'stationId': id,
        'name': name,
        'latitude': latitude,
        'longitude': longitude,
        'capacity': capacity,
        'enabled': enabled,
      });
}

class FirebaseRentalRepository implements RentalRepository {
  FirebaseRentalRepository(this._db, this._functions);
  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  Future<Map<String, Object?>> _call(String name, Map<String, Object?> data) =>
      _callFunction(_functions, name, data);

  @override
  Stream<List<Rental>> watchRentals(String uid) => _db
      .collection('rentals')
      .where('userId', isEqualTo: uid)
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs) Rental.fromMap(d.id, normalize(d.data())),
        ],
      )
      .friendly();

  @override
  Future<String> startRental(String bikeId) async {
    final data = await _call('startRental', {'bikeId': bikeId});
    return data['rentalId'] as String? ?? '';
  }

  @override
  Future<FinishResult> finishRental(String stationId) async {
    final data = await _call('finishRental', {'stationId': stationId});
    return FinishResult(
      rentalId: data['rentalId'] as String? ?? '',
      minutes: (data['minutes'] as num?)?.toInt() ?? 0,
      amountCents: (data['amountCents'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<String> createPayment(String rentalId) async {
    final data = await _call('createPayment', {'rentalId': rentalId});
    final secret = data['clientSecret'];
    if (secret is! String || secret.isEmpty) {
      throw const AppException('Төлбөрийн мэдээлэл ирсэнгүй.');
    }
    return secret;
  }
}

class StripePaymentGateway implements PaymentGateway {
  @override
  bool get isConfigured => Stripe.publishableKey.isNotEmpty;

  @override
  Future<void> pay(String clientSecret) async {
    try {
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: clientSecret,
          merchantDisplayName: 'Дугуй түрээс',
        ),
      );
      await Stripe.instance.presentPaymentSheet();
    } on StripeException catch (e) {
      if (e.error.code == FailureCode.Canceled) {
        throw const PaymentCancelled();
      }
      ErrorReporter.report(e, StackTrace.current, reason: 'Stripe failed');
      throw friendlyError(e);
    } catch (e, s) {
      ErrorReporter.report(e, s, reason: 'Stripe failed');
      throw const AppException('Төлбөр амжилтгүй боллоо. Дахин оролдоно уу.');
    }
  }
}
