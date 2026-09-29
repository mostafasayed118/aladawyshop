import 'package:flutter/material.dart';

import 'app_strings.dart';

export 'app_strings.dart' show AppStrings;

/// Reads the active MaterialApp locale, so the AR/EN floating button
/// rebuilds every screen automatically (with RTL for Arabic).
extension L10nX on BuildContext {
  AppStrings get str => AppStrings(Localizations.localeOf(this).languageCode);
}
