/// Single entry point for Material widgets and their localizations.
///
/// Flutter 3.47+ marks `package:flutter/material.dart` (and, from 3.50, the
/// `flutter_localizations` Material classes) as deprecated in favour of
/// `package:material_ui`, but the Firebase and Stripe plugins still build on
/// it. Keeping these here means a future migration touches one file.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

// ignore: deprecated_member_use
export 'package:flutter/material.dart';

/// Material, Cupertino and Widgets localizations (Mongolian dialogs, tooltips).
const List<LocalizationsDelegate<dynamic>> appLocalizationsDelegates =
    // ignore: deprecated_member_use
    GlobalMaterialLocalizations.delegates;
