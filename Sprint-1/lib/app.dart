import 'dart:async';

import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/auth_screen.dart';
import 'screens/common.dart';
import 'screens/home_screen.dart';
import 'services/app_services.dart';
import 'ui.dart';

class BikeApp extends StatefulWidget {
  const BikeApp({super.key, required this.services});

  final AppServices services;

  @override
  State<BikeApp> createState() => _BikeAppState();
}

class _BikeAppState extends State<BikeApp> {
  final _navigator = GlobalKey<NavigatorState>();
  late final Stream<String?> _uid =
      widget.services.auth.uidChanges().distinct().asBroadcastStream();
  StreamSubscription<String?>? _signOutWatch;

  @override
  void initState() {
    super.initState();
    // A sign-out or expired session can happen on any page; drop the pushed
    // pages so nothing that needs a user stays on screen.
    _signOutWatch = _uid.listen((uid) {
      if (uid == null) _navigator.currentState?.popUntil((r) => r.isFirst);
    });
  }

  @override
  void dispose() {
    _signOutWatch?.cancel();
    super.dispose();
  }

  ThemeData _theme(Brightness brightness) => ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: brandTeal,
          brightness: brightness,
        ),
        useMaterial3: true,
      );

  @override
  Widget build(BuildContext context) => AppScope(
        services: widget.services,
        child: MaterialApp(
          navigatorKey: _navigator,
          title: 'Дугуй түрээс',
          debugShowCheckedModeBanner: false,
          theme: _theme(Brightness.light),
          darkTheme: _theme(Brightness.dark),
          locale: const Locale('mn'),
          supportedLocales: const [Locale('mn'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: StreamBuilder<String?>(
            stream: _uid,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              // Keyed by uid so a different account never sees stale state.
              final uid = snapshot.data;
              return uid == null
                  ? const AuthScreen()
                  : HomeScreen(key: ValueKey(uid));
            },
          ),
        ),
      );
}
