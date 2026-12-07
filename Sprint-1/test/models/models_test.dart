import 'package:bike_sharing_flutter/models/bike.dart';
import 'package:bike_sharing_flutter/models/rental.dart';
import 'package:bike_sharing_flutter/models/station.dart';
import 'package:bike_sharing_flutter/models/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime.utc(2026, 12, 8, 9);

  group('Rental', () {
    test('parses a finished rental', () {
      final r = Rental.fromMap('r1', {
        'userId': 'u1',
        'bikeId': 'BK001',
        'status': 'payment_pending',
        'startedAt': start,
        'endedAt': start.add(const Duration(minutes: 12)),
        'minutes': 12,
        'amountCents': 600,
      });

      expect(r.status, RentalStatus.paymentPending);
      expect(r.isUnpaid, isTrue);
      expect(r.elapsed(DateTime.utc(2030)), const Duration(minutes: 12));
      expect(r.costCents(DateTime.utc(2030)), 600);
    });

    test('an active ride shows a live estimate', () {
      final r = Rental.fromMap('r2', {'status': 'active', 'startedAt': start});

      final cost =
          r.costCents(start.add(const Duration(minutes: 3, seconds: 1)));

      expect(r.isActive, isTrue);
      expect(cost, 200); // 4 started minutes x 50
    });

    test('missing fields do not crash (edge)', () {
      final r = Rental.fromMap('r3', const {});

      expect(r.bikeId, '');
      expect(r.elapsed(start), Duration.zero);
    });

    test('clock skew never gives a negative duration (edge)', () {
      final r = Rental.fromMap('r4', {'status': 'active', 'startedAt': start});

      expect(
          r.elapsed(start.subtract(const Duration(minutes: 5))), Duration.zero);
    });
  });

  test('Station.hasFreeDock', () {
    Station s(int count, {bool enabled = true}) => Station.fromMap('s', {
          'name': 'S',
          'latitude': 47.9,
          'longitude': 106.9,
          'availableCount': count,
          'capacity': 2,
          'enabled': enabled,
        });

    expect(s(1).hasFreeDock, isTrue);
    expect(s(2).hasFreeDock, isFalse);
    expect(s(0, enabled: false).hasFreeDock, isFalse);
  });

  test('Bike status parsing falls back to maintenance for unknown values', () {
    expect(Bike.fromMap('b', {'status': 'in_use'}).status, BikeStatus.inUse);
    expect(Bike.fromMap('b', {'status': '???'}).status, BikeStatus.maintenance);
  });

  test('UserProfile.initials', () {
    expect(UserProfile.fromMap('u', {'fullName': 'Ө. Анар'}).initials, 'ӨА');
    expect(UserProfile.fromMap('u', {'fullName': 'хүслэн'}).initials, 'Х');
    expect(UserProfile.fromMap('u', const {}).initials, '?');
  });
}
