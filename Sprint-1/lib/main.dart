import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_stripe/flutter_stripe.dart';

import 'app.dart';
import 'config.dart';
import 'data/firebase_repositories.dart';
import 'services/app_services.dart';
import 'services/error_reporter.dart';

/// Configuration comes from `--dart-define` / `--dart-define-from-file`;
/// see [AppConfig] and `config/app.example.json`.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    ErrorReporter.report(
      details.exception,
      details.stack,
      reason: 'Flutter framework error',
    );
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    ErrorReporter.report(error, stack, reason: 'Uncaught async error');
    return true;
  };

  const config = AppConfig.fromEnvironment();
  if (kReleaseMode) config.releaseWarnings().forEach(ErrorReporter.warn);

  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await _initFirebase(config);

  Stripe.publishableKey = config.stripePublishableKey;
  if (config.hasStripe) {
    try {
      await Stripe.instance.applySettings();
    } catch (e, s) {
      ErrorReporter.report(e, s, reason: 'Stripe init failed');
    }
  }

  final db = FirebaseFirestore.instance;
  final functions = FirebaseFunctions.instance;
  runApp(
    BikeApp(
      services: AppServices(
        config: config,
        auth: FirebaseAuthRepository(FirebaseAuth.instance, db, functions),
        profiles: FirestoreProfileRepository(db),
        fleet: FirebaseFleetRepository(db, functions),
        rentalRepository: FirebaseRentalRepository(db, functions),
        payments: StripePaymentGateway(),
      ),
    ),
  );
}

Future<void> _initFirebase(AppConfig config) async {
  // The emulator flag can never reach users: release builds ignore it.
  if (config.useEmulator && !kReleaseMode) {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        // Placeholder in the shape of a real key: Auth and Firestore accept
        // any string, but the Functions SDK rejects a malformed key.
        apiKey: 'AIzaSyLocalEmulatorOnlyNotARealKey00000',
        appId: '1:1234567890:android:demo',
        messagingSenderId: '1234567890',
        projectId: 'demo-bike-sharing',
      ),
    );
    final host = config.emulatorHost;
    await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
    FirebaseFunctions.instance.useFunctionsEmulator(host, 5001);
    return;
  }
  if (config.hasFirebaseOptions) {
    await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: config.firebaseApiKey,
        appId: config.firebaseAppId,
        messagingSenderId: config.firebaseSenderId,
        projectId: config.firebaseProjectId,
        storageBucket: config.firebaseStorageBucket.isEmpty
            ? null
            : config.firebaseStorageBucket,
        iosBundleId: config.iosBundleId.isEmpty ? null : config.iosBundleId,
      ),
    );
    return;
  }
  // Falls back to google-services.json / GoogleService-Info.plist.
  await Firebase.initializeApp();
}
