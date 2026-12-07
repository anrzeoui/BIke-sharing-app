/// Single entry point for Material widgets.
///
/// Flutter 3.47+ marks `package:flutter/material.dart` as deprecated in favour
/// of `package:material_ui`, but the Firebase and Stripe plugins still build on
/// it. Keeping the one import here means a future migration touches one file.
library;

// ignore: deprecated_member_use
export 'package:flutter/material.dart';
