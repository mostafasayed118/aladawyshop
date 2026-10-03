import 'package:adawy_core/adawy_core.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;

/// Build-time Supabase composition for shop_app — APP-LOCAL define parsing.
///
/// shop_app does NOT use `SupabaseConfig.fromEnvironment` (adawy_core):
/// that seam carries committed project defaults, which is demo-value
/// composition this app must not inherit at boot (core follow-up filed —
/// defaults should move out of core the same way).
///
/// No defaults here. A binary built without the defines FAILS CLOSED:
/// [resolve] throws at composition time, so release boots crash loudly
/// instead of silently pointing at a placeholder. Debug uses the same
/// rule — dev ergonomics come from the documented command:
///
///   flutter run --dart-define-from-file=.env
///
/// (see `.env.example`; the real `.env` is gitignored — never commit it).
class ShopSupabaseConfig {
  static SupabaseConfig resolve() {
    const url = String.fromEnvironment('SUPABASE_URL');
    const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
    if (url.isEmpty || anonKey.isEmpty) {
      final where = kReleaseMode
          ? 'RELEASE build'
          : 'debug build/test (pass overrides explicitly)';
      throw StateError(
        'shop_app composed WITHOUT backend configuration ($where): '
        'missing SUPABASE_URL / SUPABASE_ANON_KEY dart-defines. '
        'Build/run with --dart-define-from-file=.env '
        '(template: .env.example). Failing closed — no demo fallback.',
      );
    }
    return SupabaseConfig(url: url, anonKey: anonKey);
  }
}
