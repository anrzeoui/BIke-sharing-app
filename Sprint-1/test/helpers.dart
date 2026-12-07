import 'package:bike_sharing_flutter/data/repositories.dart';
import 'package:bike_sharing_flutter/models/bike.dart';
import 'package:bike_sharing_flutter/models/rental.dart';
import 'package:bike_sharing_flutter/services/app_services.dart';
import 'package:bike_sharing_flutter/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockProfileRepository extends Mock implements ProfileRepository {}

class MockFleetRepository extends Mock implements FleetRepository {}

class MockRentalRepository extends Mock implements RentalRepository {}

class MockPaymentGateway extends Mock implements PaymentGateway {}

final fixedNow = DateTime.utc(2026, 12, 8, 10);

void registerFallbacks() {
  registerFallbackValue(BikeStatus.available);
}

/// Services wired to mocks, with sensible defaults for a signed-in user.
class TestServices {
  TestServices({String uid = 'u1', bool admin = false}) {
    when(() => auth.currentUid).thenReturn(uid);
    when(() => auth.isAdmin()).thenAnswer((_) async => admin);
    when(
      () => fleet.watchStations(includeDisabled: any(named: 'includeDisabled')),
    ).thenAnswer((_) => Stream.value(const []));
    when(() => payments.isConfigured).thenReturn(true);
    services = AppServices(
      auth: auth,
      profiles: profiles,
      fleet: fleet,
      rentalRepository: rentals,
      payments: payments,
      clock: () => fixedNow,
    );
  }

  final auth = MockAuthRepository();
  final profiles = MockProfileRepository();
  final fleet = MockFleetRepository();
  final rentals = MockRentalRepository();
  final payments = MockPaymentGateway();
  late final AppServices services;

  void givenRentals(List<Rental> list) => when(
        () => rentals.watchRentals(any()),
      ).thenAnswer((_) => Stream.value(list));
}

Future<void> pumpScreen(
  WidgetTester tester,
  TestServices t,
  Widget screen,
) async {
  await tester.pumpWidget(
    AppScope(
      services: t.services,
      child: MaterialApp(home: screen),
    ),
  );
  await tester.pump();
}

Rental rental({
  String id = 'r1',
  RentalStatus status = RentalStatus.paid,
  DateTime? startedAt,
  int? minutes = 12,
  int? amountCents = 600,
  String bikeId = 'BK001',
}) =>
    Rental(
      id: id,
      userId: 'u1',
      bikeId: bikeId,
      status: status,
      startStationId: 'sukhbaatar',
      endStationId: status == RentalStatus.active ? null : 'national_park',
      startedAt: startedAt ?? fixedNow.subtract(const Duration(hours: 1)),
      endedAt: status == RentalStatus.active
          ? null
          : fixedNow.subtract(const Duration(minutes: 48)),
      minutes: status == RentalStatus.active ? null : minutes,
      amountCents: status == RentalStatus.active ? null : amountCents,
    );
