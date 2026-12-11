import 'package:bike_sharing_flutter/data/repositories.dart';
import 'package:bike_sharing_flutter/models/rental.dart';
import 'package:bike_sharing_flutter/screens/ride_screens.dart';
import 'package:bike_sharing_flutter/screens/scan_screen.dart';
import 'package:bike_sharing_flutter/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers.dart';

void main() {
  setUpAll(registerFallbacks);

  Future<void> openManualEntry(WidgetTester tester, TestServices t) async {
    await pumpScreen(tester, t, const ScanScreen(scanner: SizedBox.expand()));
    await tester.tap(find.byKey(const Key('scan.manual')));
    await tester.pumpAndSettle();
  }

  testWidgets('a malformed code is rejected before calling the server', (
    tester,
  ) async {
    final t = TestServices();
    await openManualEntry(tester, t);

    await tester.enterText(find.byKey(const Key('scan.code')), 'BK 001!');
    await tester.tap(find.byKey(const Key('scan.submit')));
    await tester.pump();

    expect(find.textContaining('Зөвхөн латин үсэг'), findsOneWidget);
    verifyNever(() => t.rentals.startRental(any()));
  });

  testWidgets('declining the tariff does not start a rental', (tester) async {
    final t = TestServices();
    await openManualEntry(tester, t);

    await tester.enterText(find.byKey(const Key('scan.code')), 'BK001');
    await tester.tap(find.byKey(const Key('scan.submit')));
    await tester.pumpAndSettle();
    expect(find.textContaining(r'$0.50 / мин'), findsOneWidget);

    await tester.tap(find.text('Болих'));
    await tester.pumpAndSettle();

    verifyNever(() => t.rentals.startRental(any()));
    expect(find.byType(ScanScreen), findsOneWidget);
  });

  testWidgets('confirmed code starts the rental and opens the ride', (
    tester,
  ) async {
    final t = TestServices();
    when(() => t.rentals.startRental('BK001')).thenAnswer((_) async => 'r1');
    t.givenRentals([rental(status: RentalStatus.active)]);
    await openManualEntry(tester, t);

    // The printed QR payload is accepted too.
    await tester.enterText(find.byKey(const Key('scan.code')), 'bike:BK001');
    await tester.tap(find.byKey(const Key('scan.submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm.ok')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    verify(() => t.rentals.startRental('BK001')).called(1);
    expect(find.byType(ActiveRideScreen), findsOneWidget);
  });

  testWidgets('a server refusal is shown and scanning can continue', (
    tester,
  ) async {
    final t = TestServices();
    when(
      () => t.rentals.startRental('BK009'),
    ).thenThrow(const AppException('Дугуй сул биш байна.'));
    await openManualEntry(tester, t);

    await tester.enterText(find.byKey(const Key('scan.code')), 'BK009');
    await tester.tap(find.byKey(const Key('scan.submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm.ok')));
    await tester.pumpAndSettle();

    expect(find.text('Дугуй сул биш байна.'), findsOneWidget);
    expect(find.byType(ScanScreen), findsOneWidget);
    final manual = tester.widget<ButtonStyleButton>(
      find.byKey(const Key('scan.manual')),
    );
    expect(manual.onPressed, isNotNull);
  });
}
