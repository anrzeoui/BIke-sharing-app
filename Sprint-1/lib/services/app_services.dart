import 'package:flutter/widgets.dart';

import '../config.dart';
import '../data/repositories.dart';
import 'rental_service.dart';

/// Everything the screens need, injected once at the top of the widget tree.
/// Production wires Firebase implementations; widget tests pass mocks.
class AppServices {
  AppServices({
    required this.auth,
    required this.profiles,
    required this.fleet,
    required this.rentalRepository,
    required this.payments,
    this.config = const AppConfig(),
    DateTime Function()? clock,
  })  : rentals = RentalService(rentalRepository, payments),
        clock = clock ?? DateTime.now;

  final AppConfig config;

  final AuthRepository auth;
  final ProfileRepository profiles;
  final FleetRepository fleet;
  final RentalRepository rentalRepository;
  final PaymentGateway payments;
  final RentalService rentals;

  /// Injectable "now" so timers and prices are testable.
  final DateTime Function() clock;
}

class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope is missing above this widget');
    return scope!.services;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => services != oldWidget.services;
}
