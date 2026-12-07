import 'package:bike_sharing_flutter/models/rental.dart';
import 'package:bike_sharing_flutter/screens/ride_screens.dart';
import 'package:bike_sharing_flutter/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers.dart';

void main() {
  late TestServices t;

  setUp(() => t = TestServices());

  testWidgets('active ride shows elapsed time and live cost', (tester) async {
    t.givenRentals([
      rental(
        status: RentalStatus.active,
        startedAt: fixedNow.subtract(const Duration(minutes: 10, seconds: 5)),
      ),
    ]);

    await pumpScreen(tester, t, const ActiveRideScreen());

    expect(find.text('00:10:05'), findsOneWidget);
    // 11 started minutes x $0.50
    expect(find.text(r'Тооцоолсон төлбөр: $5.50'), findsOneWidget);
    expect(find.byKey(const Key('ride.finish')), findsOneWidget);
  });

  testWidgets('no active ride shows a message', (tester) async {
    t.givenRentals([rental()]);

    await pumpScreen(tester, t, const ActiveRideScreen());

    expect(find.text('Идэвхтэй аялал алга.'), findsOneWidget);
  });

  testWidgets('history lists rides newest first with totals', (tester) async {
    t.givenRentals([
      rental(id: 'a', startedAt: DateTime.utc(2026, 11, 1), amountCents: 300),
      rental(id: 'b', startedAt: DateTime.utc(2026, 12, 1), amountCents: 900),
    ]);

    await pumpScreen(tester, t, const HistoryScreen());

    final a = tester.getTopLeft(find.byKey(const Key('history.a')));
    final b = tester.getTopLeft(find.byKey(const Key('history.b')));
    expect(b.dy, lessThan(a.dy));
    expect(find.text(r'$12.00'), findsOneWidget); // paid total
    expect(find.text('2'), findsOneWidget); // rides
  });

  testWidgets('empty history', (tester) async {
    t.givenRentals(const []);

    await pumpScreen(tester, t, const HistoryScreen());

    expect(find.text('Одоогоор аялал хийгээгүй байна.'), findsOneWidget);
  });

  testWidgets('unpaid receipt can be paid', (tester) async {
    t.givenRentals([rental(status: RentalStatus.paymentPending)]);
    when(() => t.rentals.createPayment('r1')).thenAnswer((_) async => 'sec');
    when(() => t.payments.pay('sec')).thenAnswer((_) async {});

    await pumpScreen(tester, t, const ReceiptScreen(rentalId: 'r1'));
    await tester.pump();
    expect(find.text(r'$6.00'), findsOneWidget);

    await tester.tap(find.byKey(const Key('receipt.pay')));
    await tester.pump();

    verify(() => t.payments.pay('sec')).called(1);
    expect(find.text('Төлбөр баталгаажихыг хүлээнэ үү.'), findsOneWidget);
  });

  testWidgets('paid receipt has no pay button', (tester) async {
    t.givenRentals([rental()]);

    await pumpScreen(tester, t, const ReceiptScreen(rentalId: 'r1'));
    await tester.pump();

    expect(find.text('Төлөгдсөн'), findsOneWidget);
    expect(find.byKey(const Key('receipt.pay')), findsNothing);
  });
}
