/// Build-time Supabase configuration  SINGLE source of truth for the
/// monorepo (multitenancy: one shared project, tenant isolated by
/// `company_id` + RLS, not by project).
///
/// Values come from `--dart-define` so nothing secret is committed:
///
///   flutter run --dart-define-from-file=.env
///
/// There are NO committed defaults  a binary built without the defines
/// carries an EMPTY config, and [resolve] throws at composition time
/// (fail-closed, ALL modes): a missing define must never silently point
/// the app at a different backend than the operator intended.
///
/// The service_role/secret key must NEVER appear here  the anon key is
/// passed per-build via `--dart-define`, never stored in source.
///
/// `.env` (gitignored) lists the values for humans and for the tooling
/// that passes them in via `--dart-define-from-file`
/// (template: `.env.example`).
class SupabaseConfig {
  final String url;
  final String anonKey;

  const SupabaseConfig({required this.url, required this.anonKey});

  /// Raw define passthrough  NO defaults. Prefer [resolve]: this const is
  /// kept only for const-context consumers and is UNVALIDATED (empty strings
  /// when the defines are absent).
  static const fromEnvironment = SupabaseConfig(
    url: String.fromEnvironment('SUPABASE_URL'),
    anonKey: String.fromEnvironment('SUPABASE_ANON_KEY'),
  );

  /// PUT-SAFETY: `url` must be https (cleartext transports would send the
  /// anon key + JWT in cleartext and downgrade realtime to ws://). Loopback
  /// http is allowed for local Supabase (`localhost` / `127.0.0.1`) only.
  static bool _isSafeUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    if (uri.scheme == 'https') return true;
    if (uri.scheme == 'http' &&
        (uri.host == 'localhost' || uri.host == '127.0.0.1')) {
      return true;
    }
    return false;
  }

  /// Fail-closed resolver: throws in ALL modes when the defines are absent.
  static SupabaseConfig resolve() {
    const c = fromEnvironment;
    if (c.url.isEmpty || c.anonKey.isEmpty) {
      throw StateError(
        'adawy_core composed WITHOUT backend configuration: missing '
        'SUPABASE_URL / SUPABASE_ANON_KEY dart-defines. Build/run with '
        '--dart-define-from-file=.env (template: .env.example). '
        'Failing closed  no committed defaults.',
      );
    }
    if (!_isSafeUrl(c.url)) {
      throw StateError(
        'adawy_core SUPABASE_URL must be https (loopback http allowed for '
        'local development only): url=${c.url}. '
        'Refusing cleartext backend configuration.',
      );
    }
    return c;
  }

  /// True when the anon key is a real JWT-ish value (guards against a build
  /// that shipped with an empty define).
  bool get isConfigured => url.isNotEmpty && anonKey.length > 40;
}
