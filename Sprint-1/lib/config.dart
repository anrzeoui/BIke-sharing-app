/// Build-time configuration, read from `--dart-define` values.
///
/// Production builds pass a file that is kept out of git:
/// `flutter build appbundle --dart-define-from-file=config/prod.json`
/// (see `config/app.example.json`). Nothing secret belongs here: the Firebase
/// web API key and the Stripe publishable key are public by design.
library;

class AppConfig {
  const AppConfig({
    this.useEmulator = false,
    this.emulatorHost = '10.0.2.2',
    this.firebaseApiKey = '',
    this.firebaseAppId = '',
    this.firebaseSenderId = '',
    this.firebaseProjectId = '',
    this.firebaseStorageBucket = '',
    this.iosBundleId = '',
    this.stripePublishableKey = '',
    this.mapTileUrl = defaultTileUrl,
  });

  /// Reads every value from the compile-time environment.
  const AppConfig.fromEnvironment()
      : useEmulator = const bool.fromEnvironment('USE_FIREBASE_EMULATOR'),
        emulatorHost = const String.fromEnvironment(
          'FIREBASE_EMULATOR_HOST',
          defaultValue: '10.0.2.2',
        ),
        firebaseApiKey = const String.fromEnvironment('FIREBASE_API_KEY'),
        firebaseAppId = const String.fromEnvironment('FIREBASE_APP_ID'),
        firebaseSenderId = const String.fromEnvironment('FIREBASE_SENDER_ID'),
        firebaseProjectId = const String.fromEnvironment('FIREBASE_PROJECT_ID'),
        firebaseStorageBucket = const String.fromEnvironment(
          'FIREBASE_STORAGE_BUCKET',
        ),
        iosBundleId = const String.fromEnvironment('IOS_BUNDLE_ID'),
        stripePublishableKey = const String.fromEnvironment(
          'STRIPE_PUBLISHABLE_KEY',
        ),
        mapTileUrl = const String.fromEnvironment(
          'MAP_TILE_URL',
          defaultValue: defaultTileUrl,
        );

  /// OpenStreetMap's public tiles are fine for development and light use.
  /// Heavy production traffic should use a commercial provider (MAP_TILE_URL).
  static const defaultTileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  /// Android application id; also sent as the map tile User-Agent.
  static const packageName = 'mn.bikesharing.app';

  final bool useEmulator;

  /// `10.0.2.2` reaches the host from the Android emulator; use the
  /// computer's LAN address for a physical device.
  final String emulatorHost;

  final String firebaseApiKey;
  final String firebaseAppId;
  final String firebaseSenderId;
  final String firebaseProjectId;
  final String firebaseStorageBucket;
  final String iosBundleId;
  final String stripePublishableKey;
  final String mapTileUrl;

  /// True when Firebase options come from dart-defines rather than the
  /// native `google-services.json` / `GoogleService-Info.plist` files.
  bool get hasFirebaseOptions =>
      firebaseApiKey.isNotEmpty &&
      firebaseAppId.isNotEmpty &&
      firebaseSenderId.isNotEmpty &&
      firebaseProjectId.isNotEmpty;

  bool get hasStripe => stripePublishableKey.isNotEmpty;

  /// Settings that look wrong for a store build; logged at start-up.
  /// The emulator flag is ignored in release mode, so it is only reported.
  List<String> releaseWarnings() => [
        if (useEmulator) 'USE_FIREBASE_EMULATOR is ignored in release builds',
        if (!hasStripe) 'STRIPE_PUBLISHABLE_KEY is not set: payment is off',
        if (stripePublishableKey.startsWith('pk_test_'))
          'STRIPE_PUBLISHABLE_KEY is a test key',
        if (hasStripe && !stripePublishableKey.startsWith('pk_'))
          'STRIPE_PUBLISHABLE_KEY must start with pk_',
        if (!mapTileUrl.startsWith('https://')) 'MAP_TILE_URL should use https',
      ];
}
