import 'package:bike_sharing_flutter/data/repositories.dart';
import 'package:bike_sharing_flutter/screens/auth_screen.dart';
import 'package:bike_sharing_flutter/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers.dart';

void main() {
  late TestServices t;

  setUp(() => t = TestServices());

  Future<void> fill(WidgetTester tester, String key, String text) =>
      tester.enterText(find.byKey(Key(key)), text);

  testWidgets('invalid sign-in input shows errors and calls nothing', (
    tester,
  ) async {
    await pumpScreen(tester, t, const AuthScreen());

    await fill(tester, 'auth.email', 'not-an-email');
    await tester.tap(find.byKey(const Key('auth.submit')));
    await tester.pump();

    expect(find.text('Имэйл буруу байна'), findsOneWidget);
    expect(find.text('Нууц үгээ оруулна уу'), findsOneWidget);
    verifyNever(
      () => t.auth.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    );
  });

  testWidgets('valid sign-in calls the repository', (tester) async {
    when(
      () => t.auth.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async {});
    await pumpScreen(tester, t, const AuthScreen());

    await fill(tester, 'auth.email', 'anar@must.edu.mn');
    await fill(tester, 'auth.password', 'anything');
    await tester.tap(find.byKey(const Key('auth.submit')));
    await tester.pump();

    verify(
      () => t.auth.signIn(email: 'anar@must.edu.mn', password: 'anything'),
    ).called(1);
  });

  testWidgets('registration enforces the Lab 12 password rule', (
    tester,
  ) async {
    await pumpScreen(tester, t, const AuthScreen());
    await tester.tap(find.text('Шинэ бүртгэл үүсгэх'));
    await tester.pump();

    await fill(tester, 'auth.name', 'Ө. Анар');
    await fill(tester, 'auth.email', 'anar@must.edu.mn');
    await fill(tester, 'auth.password', 'password1');
    await tester.tap(find.byKey(const Key('auth.submit')));
    await tester.pump();

    expect(find.text('Дор хаяж 1 том үсэг оруулна уу'), findsOneWidget);
    verifyNever(
      () => t.auth.register(
        fullName: any(named: 'fullName'),
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    );
  });

  testWidgets('a backend error is shown to the user', (tester) async {
    when(
      () => t.auth.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenThrow(const AppException('Имэйл эсвэл нууц үг буруу байна.'));
    await pumpScreen(tester, t, const AuthScreen());

    await fill(tester, 'auth.email', 'anar@must.edu.mn');
    await fill(tester, 'auth.password', 'wrong');
    await tester.tap(find.byKey(const Key('auth.submit')));
    await tester.pump();

    expect(find.text('Имэйл эсвэл нууц үг буруу байна.'), findsOneWidget);
  });
}
