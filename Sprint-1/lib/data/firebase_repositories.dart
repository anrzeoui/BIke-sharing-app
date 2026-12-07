import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_stripe/flutter_stripe.dart';

import '../models/bike.dart';
import '../models/rental.dart';
import '../models/station.dart';
import '../models/user_profile.dart';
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

AppException _friendly(Object error) => switch (error) {
      FirebaseFunctionsException(:final message) => AppException(
          message ?? 'Серверийн алдаа.',
        ),
      FirebaseAuthException(:final code) => AppException(_authMessage(code)),
      FirebaseException(:final message) => AppException(
          message ?? 'Сүлжээний алдаа.',
        ),
      _ => AppException('$error'),
    };

String _authMessage(String code) => switch (code) {
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' =>
        'Имэйл эсвэл нууц үг буруу байна.',
      'email-already-in-use' => 'Энэ имэйлээр бүртгэл үүссэн байна.',
      'weak-password' => 'Нууц үг хэт сул байна.',
      'too-many-requests' => 'Олон удаа оролдлоо. Түр хүлээнэ үү.',
      'network-request-failed' => 'Интернэт холболтоо шалгана уу.',
      _ => 'Нэвтрэхэд алдаа гарлаа ($code).',
    };

Future<T> _guard<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on AppException {
    rethrow;
  } catch (e) {
    throw _friendly(e);
  }
}

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth, this._db);
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  @override
  Stream<String?> uidChanges() => _auth.authStateChanges().map((u) => u?.uid);

  @override
  String? get currentUid => _auth.currentUser?.uid;

  @override
  Future<void> signIn({required String email, required String password}) =>
      _guard(
        () => _auth.signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        ),
      );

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
        await _db.collection('users').doc(user.uid).set({
          'fullName': fullName.trim(),
          'email': user.email,
          'createdAt': FieldValue.serverTimestamp(),
        });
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
    } on FirebaseAuthException {
      return false;
    }
  }
}

class FirestoreProfileRepository implements ProfileRepository {
  FirestoreProfileRepository(this._db);
  final FirebaseFirestore _db;

  @override
  Stream<UserProfile?> watchProfile(String uid) =>
      _db.collection('users').doc(uid).snapshots().map((d) =>
          d.exists ? UserProfile.fromMap(d.id, normalize(d.data()!)) : null);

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
    return q.snapshots().map(_stations);
  }

  @override
  Stream<List<Bike>> watchBikesAt(String stationId) => _db
      .collection('bikes')
      .where('stationId', isEqualTo: stationId)
      .snapshots()
      .map(_bikes);

  @override
  Stream<List<Bike>> watchAllBikes() =>
      _db.collection('bikes').snapshots().map(_bikes);

  @override
  Future<List<Station>> stationsWithFreeDock() => _guard(() async {
        final s = await _db
            .collection('stations')
            .where('enabled', isEqualTo: true)
            .get();
        return _stations(s).where((st) => st.hasFreeDock).toList();
      });

  Future<Map<String, Object?>> _call(String name, Map<String, Object?> data) =>
      _guard(() async {
        final result = await _functions.httpsCallable(name).call<Object?>(data);
        final value = result.data;
        return value is Map ? Map<String, Object?>.from(value) : const {};
      });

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
      _guard(() async {
        final result = await _functions.httpsCallable(name).call<Object?>(data);
        final value = result.data;
        return value is Map ? Map<String, Object?>.from(value) : const {};
      });

  @override
  Stream<List<Rental>> watchRentals(String uid) =>
      _db.collection('rentals').where('userId', isEqualTo: uid).snapshots().map(
            (s) => [
              for (final d in s.docs) Rental.fromMap(d.id, normalize(d.data())),
            ],
          );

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
  Future<void> pay(String clientSecret) => _guard(() async {
        await Stripe.instance.initPaymentSheet(
          paymentSheetParameters: SetupPaymentSheetParameters(
            paymentIntentClientSecret: clientSecret,
            merchantDisplayName: 'Bike Sharing',
          ),
        );
        await Stripe.instance.presentPaymentSheet();
      });
}
