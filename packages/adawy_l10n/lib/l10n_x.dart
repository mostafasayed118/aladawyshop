import 'package:flutter/material.dart';

import 'app_strings.dart';

export 'app_strings.dart' show AppStrings;
// L10N-SPLIT stability contract: the 64 l10n_x importers see every
// getter with zero edits — all four ownership extensions re-exported.
export 'app_strings_group.dart';
export 'app_strings_pack.dart';
export 'app_strings_print.dart';
export 'app_strings_shop.dart';

/// Reads the active MaterialApp locale, so the AR/EN floating button
/// rebuilds every screen automatically (with RTL for Arabic).
extension L10nX on BuildContext {
  AppStrings get str => AppStrings(Localizations.localeOf(this).languageCode);
}
