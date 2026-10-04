import 'app_strings.dart';

/// Shop-app strings (apps/shop_app) — SHOP-R1.
///
/// Owned by the shop session: shop-specific NEW getters live here as an
/// extension so `app_strings.dart` stays shared-app neutral (PM ownership
/// contract — append-only, same pattern as `app_strings_group.dart`).
/// Import this file wherever `AppStrings` shop getters are used:
///
/// ```dart
/// import 'package:adawy_l10n/app_strings_shop.dart';
/// final str = context.str;
/// Text(str.shopSyncJustNow);
/// ```
extension ShopStrings on AppStrings {
  // ── SHOP-R1: calm sync presence ──
  String get shopSyncJustNow =>
      isAr ? 'آخر مزامنة: الآن' : 'Last synced: just now';
  String shopLastSyncAgo(String ago) =>
      isAr ? 'آخر مزامنة: $ago' : 'Last synced: $ago';
  String shopAgoMin(int n) => isAr ? 'قبل $n د' : '${n}m ago';
  String shopAgoHours(int n) => isAr ? 'قبل $n س' : '${n}h ago';
  String shopAgoDays(int n) => isAr ? 'قبل $n ي' : '${n}d ago';
}
