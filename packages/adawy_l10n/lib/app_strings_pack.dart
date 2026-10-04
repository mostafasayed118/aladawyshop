import 'app_strings.dart';

/// Pack-app strings (apps/pack_app) — PACK-R1 builder UX.
///
/// Owned by the pack session: pack-specific getters live here as an
/// extension so `app_strings.dart` stays shared-app neutral (PM ownership
/// contract). Append-only — never rename/merge existing getters. Import
/// this file wherever `AppStrings` pack getters are used:
///
/// ```dart
/// import 'package:adawy_l10n/app_strings_pack.dart';
/// final str = context.str;
/// Text(str.packErrRequired);
/// ```
extension PackStrings on AppStrings {
  // ── PACK-R1: builder validate-on-leave (mirrors the canProceed gates) ──
  String get packErrRequired =>
      isAr ? 'الحقل ده مطلوب' : 'This field is required';
  String get packErrEmail =>
      isAr ? 'اكتب بريد إلكتروني صحيح' : 'Enter a valid email address';
  String get packErrPhone =>
      isAr ? 'اكتب رقم موبايل صحيح' : 'Enter a valid phone number';
}
