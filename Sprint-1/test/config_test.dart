import 'package:bike_sharing_flutter/config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('defaults have no Firebase options and no payment', () {
    const config = AppConfig();
    expect(config.hasFirebaseOptions, isFalse);
    expect(config.hasStripe, isFalse);
    expect(config.mapTileUrl, AppConfig.defaultTileUrl);
  });

  test('Firebase options need key, app, sender and project ids', () {
    const partial = AppConfig(firebaseApiKey: 'k', firebaseAppId: 'a');
    const full = AppConfig(
      firebaseApiKey: 'k',
      firebaseAppId: 'a',
      firebaseSenderId: 's',
      firebaseProjectId: 'p',
    );
    expect(partial.hasFirebaseOptions, isFalse);
    expect(full.hasFirebaseOptions, isTrue);
  });

  test('a clean live config has no release warnings', () {
    const config = AppConfig(stripePublishableKey: 'pk_live_123');
    expect(config.releaseWarnings(), isEmpty);
  });

  test('release warnings catch emulator, test or bad keys and http tiles', () {
    const config = AppConfig(
      useEmulator: true,
      stripePublishableKey: 'pk_test_123',
      mapTileUrl: 'http://tiles.example/{z}/{x}/{y}.png',
    );
    expect(config.releaseWarnings(), hasLength(3));
    expect(
      const AppConfig(stripePublishableKey: 'sk_live_oops').releaseWarnings(),
      contains('STRIPE_PUBLISHABLE_KEY must start with pk_'),
    );
    expect(
      const AppConfig().releaseWarnings(),
      contains('STRIPE_PUBLISHABLE_KEY is not set: payment is off'),
    );
  });
}
