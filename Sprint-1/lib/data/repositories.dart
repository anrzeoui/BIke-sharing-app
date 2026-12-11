/// Data-layer contracts (Lab 5 layered architecture).
///
/// Screens and services depend only on these interfaces. `firebase_*.dart`
/// implements them against Firebase; tests replace them with mocks (Lab 10).
library;

import '../models/bike.dart';
import '../models/rental.dart';
import '../models/station.dart';
import '../models/user_profile.dart';

/// A user-facing failure; [message] is safe to show in a SnackBar.
class AppException implements Exception {
  const AppException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The user closed the payment sheet; nothing was charged.
class PaymentCancelled extends AppException {
  const PaymentCancelled() : super('Төлбөрийг цуцаллаа.');
}

abstract interface class AuthRepository {
  /// Emits the signed-in user's uid, or `null` when signed out.
  Stream<String?> uidChanges();
  String? get currentUid;
  Future<void> signIn({required String email, required String password});
  Future<void> register({
    required String fullName,
    required String email,
    required String password,
  });
  Future<void> sendPasswordReset(String email);
  Future<void> signOut();

  /// True when the ID token carries the `admin` custom claim.
  Future<bool> isAdmin();

  /// Deletes the profile and the sign-in account, then signs out.
  /// Refused by the server while a ride is active or unpaid.
  Future<void> deleteAccount();
}

abstract interface class ProfileRepository {
  Stream<UserProfile?> watchProfile(String uid);
  Future<void> updateProfile(
    String uid, {
    required String fullName,
    required String phone,
  });
}

abstract interface class FleetRepository {
  Stream<List<Station>> watchStations({bool includeDisabled = false});
  Stream<List<Bike>> watchBikesAt(String stationId);
  Stream<List<Bike>> watchAllBikes();
  Future<List<Station>> stationsWithFreeDock();

  // Admin operations (callable functions check the admin claim).
  Future<void> setBikeStatus(String bikeId, BikeStatus status);
  Future<void> addBike(String bikeId, String stationId);
  Future<void> saveStation({
    required String id,
    required String name,
    required double latitude,
    required double longitude,
    required int capacity,
    required bool enabled,
  });
}

/// Result of `finishRental` on the server.
class FinishResult {
  const FinishResult({
    required this.rentalId,
    required this.minutes,
    required this.amountCents,
  });
  final String rentalId;
  final int minutes;
  final int amountCents;
}

abstract interface class RentalRepository {
  Stream<List<Rental>> watchRentals(String uid);
  Future<String> startRental(String bikeId);
  Future<FinishResult> finishRental(String stationId);

  /// Creates a payment intent and returns its client secret.
  Future<String> createPayment(String rentalId);
}

abstract interface class PaymentGateway {
  bool get isConfigured;

  /// Presents the payment sheet for [clientSecret]; throws if cancelled.
  Future<void> pay(String clientSecret);
}
