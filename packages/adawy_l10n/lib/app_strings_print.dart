import 'app_strings.dart';

/// Print-app strings (apps/print_app) — PRINT-R1.
///
/// Owned by the print session: print-specific getters live here as an
/// extension so `app_strings.dart` stays shared-app neutral (PM ownership
/// contract, same pattern as app_strings_group.dart). Import this file
/// wherever `AppStrings` print getters are used:
///
/// ```dart
/// import 'package:adawy_l10n/app_strings_print.dart';
/// final str = context.str;
/// Text(str.printErrEmail);
/// ```
extension PrintStrings on AppStrings {
  // ── Print PRINT-R1: per-step validate-on-leave error copy ──
  String get printErrRequired => isAr ? 'ده مطلوب' : 'This is required';
  String get printErrEmail =>
      isAr ? 'اكتب بريد إلكتروني صحيح' : 'Enter a valid email';
  String get printErrPhone => isAr
      ? 'اكتب رقم موبايل صحيح — ٦ أرقام على الأقل'
      : 'Enter a valid phone — at least 6 digits';

  // ── Print PRINT-BACKEND-SEAM: stable failure-code copy (PM rulings 2+3).
  // `server` keeps the legacy printSubmitError fallback — no fourth getter.
  String get printSubmitNetwork => isAr
      ? 'مشكلة في الاتصال — اتأكد من النت وجرب تاني'
      : 'Connection problem — check your network and try again';
  String get printSubmitRateLimited => isAr
      ? 'في محاولات كتير من الجهاز ده — استنى شوية وجرب تاني'
      : 'Too many attempts from this device — wait a moment and try again';
  String get printSubmitRejected => isAr
      ? 'الطلب اتأخر أو اترفض — راجع البيانات وجرب تاني'
      : 'The request was rejected — review the details and try again';
}
