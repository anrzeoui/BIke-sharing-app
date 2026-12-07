import 'screens/auth_screen.dart';
import 'screens/common.dart';
import 'screens/home_screen.dart';
import 'services/app_services.dart';
import 'ui.dart';

class BikeApp extends StatelessWidget {
  const BikeApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) => AppScope(
        services: services,
        child: MaterialApp(
          title: 'Дугуй түрээс',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: brandTeal),
            useMaterial3: true,
          ),
          home: StreamBuilder<String?>(
            stream: services.auth.uidChanges(),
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
