// Lab 10: unit tests in Arrange-Act-Assert form, ported from
// lab10/test/test_rental_calculator.py to the Dart pricing used by the app.
import 'package:bike_sharing_flutter/domain/pricing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PricingPolicy.costForMinutes', () {
    test('charges rate per minute for a normal ride', () {
      // Arrange
      const policy = PricingPolicy.standard;
      // Act
      final cents = policy.costForMinutes(10);
      // Assert
      expect(cents, 500);
    });

    test('applies a percentage discount', () {
      const policy = PricingPolicy(discountPercent: 20);

      final cents = policy.costForMinutes(10);

      expect(cents, 400);
    });

    test('never charges less than the minimum (edge: 0 minutes)', () {
      expect(PricingPolicy.standard.costForMinutes(0), 50);
    });

    test('100% discount still charges the minimum', () {
      expect(const PricingPolicy(discountPercent: 100).costForMinutes(30), 50);
    });

    test('handles a very long ride without overflow (edge: 24 h)', () {
      expect(PricingPolicy.standard.costForMinutes(24 * 60), 72000);
    });

    test('rejects negative minutes (edge)', () {
      expect(
        () => PricingPolicy.standard.costForMinutes(-1),
        throwsArgumentError,
      );
    });

    test('rejects a discount outside 0..100 (edge)', () {
      expect(
        () => const PricingPolicy(discountPercent: 101).costForMinutes(5),
        throwsRangeError,
      );
    });
  });

  group('PricingPolicy.billableMinutes', () {
    test('bills every started minute', () {
      expect(PricingPolicy.billableMinutes(const Duration(seconds: 61)), 2);
      expect(PricingPolicy.billableMinutes(const Duration(minutes: 2)), 2);
    });

    test('a ride is at least one minute (edge: 0 s)', () {
      expect(PricingPolicy.billableMinutes(Duration.zero), 1);
    });

    test('rejects negative durations (edge)', () {
      expect(
        () => PricingPolicy.billableMinutes(const Duration(seconds: -1)),
        throwsArgumentError,
      );
    });

    test('matches functions/pricing.js for the same ride', () {
      // pricing.test.js: costForMinutes(600) === 30000
      expect(PricingPolicy.standard.costFor(const Duration(hours: 10)), 30000);
    });
  });

  group('formatting', () {
    test('formatCents', () {
      expect(formatCents(1250), r'$12.50');
      expect(formatCents(5), r'$0.05');
      expect(formatCents(-300), r'-$3.00');
    });

    test('formatDuration', () {
      expect(formatDuration(const Duration(minutes: 7)), '7 мин');
      expect(formatDuration(const Duration(minutes: 75)), '1 ц 15 мин');
    });
  });
}
