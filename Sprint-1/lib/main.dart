import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_stripe/flutter_stripe.dart';

import 'app.dart';
import 'data/firebase_repositories.dart';
import 'services/app_services.dart';

/// Run with `--dart-define=STRIPE_PUBLISHABLE_KEY=pk_...` to enable payment,
/// and `--dart-define=USE_FIREBASE_EMULATOR=true` for the local emulators.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const localFirebase = bool.fromEnvironment('USE_FIREBASE_EMULATOR');
  if (localFirebase) {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'demo-api-key',
        appId: '1:1234567890:android:demo',
        messagingSenderId: '1234567890',
        projectId: 'demo-bike-sharing',
      ),
    );
    await FirebaseAuth.instance.useAuthEmulator('10.0.2.2', 9099);
    FirebaseFirestore.instance.useFirestoreEmulator('10.0.2.2', 8080);
    FirebaseFunctions.instance.useFunctionsEmulator('10.0.2.2', 5001);
  } else {
    await Firebase.initializeApp();
  }
  Stripe.publishableKey = const String.fromEnvironment(
    'STRIPE_PUBLISHABLE_KEY',
  );

  final db = FirebaseFirestore.instance;
  final functions = FirebaseFunctions.instance;
  runApp(
    BikeApp(
      services: AppServices(
        auth: FirebaseAuthRepository(FirebaseAuth.instance, db),
        profiles: FirestoreProfileRepository(db),
        fleet: FirebaseFleetRepository(db, functions),
        rentalRepository: FirebaseRentalRepository(db, functions),
        payments: StripePaymentGateway(),
      ),
    ),
  );
}
