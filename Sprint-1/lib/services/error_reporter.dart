import 'dart:developer' as developer;

/// Single place unexpected errors go. Users see a short Mongolian message; the
/// details land here, in `flutter logs` / Logcat.
///
/// To add crash reporting (e.g. Firebase Crashlytics), forward from [report].
abstract final class ErrorReporter {
  static void report(Object error, StackTrace? stack, {String reason = ''}) {
    developer.log(
      reason.isEmpty ? 'Unexpected error' : reason,
      name: 'bike_sharing',
      error: error,
      stackTrace: stack,
      level: 1000, // SEVERE
    );
  }

  static void warn(String message) =>
      developer.log(message, name: 'bike_sharing', level: 900); // WARNING
}
