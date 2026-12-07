// Lab 10: mocks isolate the service from Firebase and Stripe.
import 'package:bike_sharing_flutter/data/repositories.dart';
import 'package:bike_sharing_flutter/models/rental.dart';
import 'package:bike_sharing_flutter/services/rental_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers.dart';

void main() {
  late MockRentalRepository repo;
  late MockPaymentGateway gateway;
  late RentalService service;

  setUp(() {
    repo = MockRentalRepository();
    gateway = MockPaymentGateway();
    service = RentalService(repo, gateway);
  });

  group('pay', () {
    test('creates a payment intent, then shows the sheet with its secret',
        () async {
      // Arrange
      when(() => gateway.isConfigured).thenReturn(true);
      when(() => repo.createPayment('r1')).thenAnswer((_) async => 'pi_secret');
      when(() => gateway.pay(any())).thenAnswer((_) async {});

      // Act
      await service.pay('r1');

      // Assert
      verifyInOrder([
        () => repo.createPayment('r1'),
        () => gateway.pay('pi_secret'),
      ]);
    });

    test('does not call the server when Stripe is not configured', () async {
      when(() => gateway.isConfigured).thenReturn(false);

      await expectLater(service.pay('r1'), throwsA(isA<AppException>()));

      verifyNever(() => repo.createPayment(any()));
    });

    test('a server failure is passed on and no sheet is shown', () async {
      when(() => gateway.isConfigured).thenReturn(true);
      when(
        () => repo.createPayment('r1'),
      ).thenThrow(const AppException('Төлөх түрээс олдсонгүй.'));

      await expectLater(service.pay('r1'), throwsA(isA<AppException>()));

      verifyNever(() => gateway.pay(any()));
    });
  });

  test('start and finish delegate to the repository', () async {
    when(() => repo.startRental('BK001')).thenAnswer((_) async => 'r9');
    when(() => repo.finishRental('st1')).thenAnswer(
      (_) async =>
          const FinishResult(rentalId: 'r9', minutes: 4, amountCents: 200),
    );

    expect(await service.start('BK001'), 'r9');
    expect((await service.finish('st1')).amountCents, 200);
  });

  group('history helpers', () {
    final list = [
      rental(id: 'old', startedAt: DateTime.utc(2026, 11, 1)),
      rental(
          id: 'unpaid', status: RentalStatus.paymentPending, amountCents: 250),
      rental(
          id: 'now',
          status: RentalStatus.active,
          startedAt: fixedNow.subtract(const Duration(minutes: 5))),
      rental(
          id: 'mid',
          startedAt: DateTime.utc(2026, 11, 20),
          minutes: 30,
          amountCents: 1500),
    ];

    test('history is newest first', () {
      expect(RentalService.history(list).map((r) => r.id), [
        'now',
        'unpaid',
        'mid',
        'old',
      ]);
    });

    test('active and unpaid lookups', () {
      expect(RentalService.active(list)?.id, 'now');
      expect(RentalService.unpaid(list)?.id, 'unpaid');
      expect(RentalService.active(const []), isNull);
    });

    test('summary ignores the ride in progress', () {
      final s = RentalService.summarize(list);

      expect(s.rides, 3);
      expect(s.minutes, 12 + 12 + 30);
      expect(s.paidCents, 600 + 1500);
      expect(s.unpaidCents, 250);
    });

    test('summary of nothing is empty (edge)', () {
      expect(RentalService.summarize(const []).rides, 0);
    });
  });
}
