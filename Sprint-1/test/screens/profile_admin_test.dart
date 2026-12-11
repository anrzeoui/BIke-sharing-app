import 'package:bike_sharing_flutter/data/repositories.dart';
import 'package:bike_sharing_flutter/models/bike.dart';
import 'package:bike_sharing_flutter/models/user_profile.dart';
import 'package:bike_sharing_flutter/screens/admin_screen.dart';
import 'package:bike_sharing_flutter/screens/profile_screen.dart';
import 'package:bike_sharing_flutter/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers.dart';

const _profile = UserProfile(
  uid: 'u1',
  fullName: 'Ө. Анар',
  email: 'anar@must.edu.mn',
  phone: '99112233',
);

void main() {
  setUpAll(registerFallbacks);

  TestServices withProfile({bool admin = false}) {
    final t = TestServices(admin: admin);
    when(
      () => t.profiles.watchProfile('u1'),
    ).thenAnswer((_) => Stream.value(_profile));
    t.givenRentals([rental()]);
    return t;
  }

  testWidgets('profile shows the user and hides admin for normal users', (
    tester,
  ) async {
    final t = withProfile();

    await pumpScreen(tester, t, const ProfileScreen());
    await tester.pump();

    expect(find.text('anar@must.edu.mn'), findsOneWidget);
    expect(find.text('ӨА'), findsOneWidget);
    expect(find.byKey(const Key('profile.admin')), findsNothing);
  });

  testWidgets('admin users get the operator link', (tester) async {
    final t = withProfile(admin: true);

    await pumpScreen(tester, t, const ProfileScreen());
    await tester.pump();

    expect(find.byKey(const Key('profile.admin')), findsOneWidget);
  });

  testWidgets('invalid phone is not saved', (tester) async {
    final t = withProfile();
    await pumpScreen(tester, t, const ProfileScreen());
    await tester.pump();

    await tester.enterText(find.byKey(const Key('profile.phone')), '123');
    await tester.ensureVisible(find.byKey(const Key('profile.save')));
    await tester.tap(find.byKey(const Key('profile.save')));
    await tester.pump();

    expect(find.text('Утасны дугаар 8 оронтой байна'), findsOneWidget);
    verifyNever(
      () => t.profiles.updateProfile(
        any(),
        fullName: any(named: 'fullName'),
        phone: any(named: 'phone'),
      ),
    );
  });

  testWidgets('valid profile edit is saved', (tester) async {
    final t = withProfile();
    when(
      () => t.profiles.updateProfile(
        any(),
        fullName: any(named: 'fullName'),
        phone: any(named: 'phone'),
      ),
    ).thenAnswer((_) async {});
    await pumpScreen(tester, t, const ProfileScreen());
    await tester.pump();

    await tester.enterText(find.byKey(const Key('profile.phone')), '88001122');
    await tester.ensureVisible(find.byKey(const Key('profile.save')));
    await tester.tap(find.byKey(const Key('profile.save')));
    await tester.pump();

    verify(
      () => t.profiles.updateProfile(
        'u1',
        fullName: 'Ө. Анар',
        phone: '88001122',
      ),
    ).called(1);
  });

  testWidgets('operator puts a bike into maintenance', (tester) async {
    final t = TestServices(admin: true);
    when(() => t.fleet.watchAllBikes()).thenAnswer(
      (_) => Stream.value(const [
        Bike(id: 'BK001', status: BikeStatus.available, stationId: 's1'),
        Bike(id: 'BK002', status: BikeStatus.inUse),
      ]),
    );
    when(
      () => t.fleet.setBikeStatus(any(), any()),
    ).thenAnswer((_) async {});

    await pumpScreen(tester, t, const AdminScreen());
    await tester.pump();

    // A bike being ridden cannot be changed.
    expect(find.byKey(const Key('admin.bike.BK002.menu')), findsNothing);

    await tester.tap(find.byKey(const Key('admin.bike.BK001.menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Засварт').last);
    await tester.pumpAndSettle();

    verify(
      () => t.fleet.setBikeStatus('BK001', BikeStatus.maintenance),
    ).called(1);
  });

  testWidgets('station dialog validates and returns a draft', (tester) async {
    StationDraft? draft;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => draft = await showDialog<StationDraft>(
              context: context,
              builder: (_) => const StationDialog(),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('station.id')), 'zaisan');
    await tester.enterText(find.byKey(const Key('station.name')), 'Зайсан');
    await tester.enterText(find.byKey(const Key('station.lat')), '95');
    await tester.enterText(find.byKey(const Key('station.lng')), '106.92');
    await tester.tap(find.byKey(const Key('station.save')));
    await tester.pump();
    expect(find.text('Өргөрөг -90…90 байна'), findsOneWidget);
    expect(draft, isNull);

    await tester.enterText(find.byKey(const Key('station.lat')), '47.88');
    await tester.tap(find.byKey(const Key('station.save')));
    await tester.pumpAndSettle();

    expect(draft?.id, 'zaisan');
    expect(draft?.latitude, 47.88);
    expect(draft?.capacity, 10);
    expect(draft?.enabled, isTrue);
  });

  testWidgets('account deletion needs confirmation', (tester) async {
    final t = withProfile();
    when(() => t.auth.deleteAccount()).thenAnswer((_) async {});
    await pumpScreen(tester, t, const ProfileScreen());
    await tester.pump();

    await tester.scrollUntilVisible(
      find.byKey(const Key('profile.delete')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('profile.delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Болих'));
    await tester.pumpAndSettle();
    verifyNever(() => t.auth.deleteAccount());

    await tester.tap(find.byKey(const Key('profile.delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm.ok')));
    // The spinner runs until the auth listener leaves this page.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    verify(() => t.auth.deleteAccount()).called(1);
  });

  testWidgets('a refused deletion explains why', (tester) async {
    final t = withProfile();
    when(() => t.auth.deleteAccount()).thenThrow(
      const AppException('Идэвхтэй эсвэл төлөөгүй аялал байна.'),
    );
    await pumpScreen(tester, t, const ProfileScreen());
    await tester.pump();

    await tester.scrollUntilVisible(
      find.byKey(const Key('profile.delete')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('profile.delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm.ok')));
    await tester.pumpAndSettle();

    expect(find.text('Идэвхтэй эсвэл төлөөгүй аялал байна.'), findsOneWidget);
  });

  testWidgets('sign out asks first', (tester) async {
    final t = withProfile();
    when(() => t.auth.signOut()).thenAnswer((_) async {});
    await pumpScreen(tester, t, const ProfileScreen());
    await tester.pump();

    await tester.scrollUntilVisible(
      find.byKey(const Key('profile.signOut')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('profile.signOut')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm.ok')));
    await tester.pumpAndSettle();

    verify(() => t.auth.signOut()).called(1);
  });
}
