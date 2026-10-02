/// Build-time Supabase configuration — SINGLE source of truth for the
/// monorepo (multitenancy: one shared project, tenant isolated by
/// `company_id` + RLS, not by project).
///
/// Values come from `--dart-define` so nothing secret is committed:
///
///   flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
///
/// The defaults below are the project's PUBLIC values (URL + publishable anon
/// key), which are safe to ship: RLS — not key secrecy — is the security
/// boundary, and the anon key is designed to be embedded in clients. The
/// service_role/secret key must NEVER appear here.
///
/// `.env` (gitignored) lists the same values for humans and for the tooling
/// that passes them in via `--dart-define-from-file`.
class SupabaseConfig {
  final String url;
  final String anonKey;

  const SupabaseConfig({required this.url, required this.anonKey});

  /// Public project values. Override per environment with `--dart-define`.
  static const fromEnvironment = SupabaseConfig(
    url: String.fromEnvironment(
      'SUPABASE_URL',
      defaultValue: 'https://luypziuvhstbqdrfdqkl.supabase.co',
    ),
    anonKey: String.fromEnvironment(
      'SUPABASE_ANON_KEY',
      defaultValue:
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9'
          '.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imx1eXB6aXV2aHN0YnFkcmZkcWtsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTA2NjExMTksImV4cCI6MjEwNjIzNzExOX0'
          '.ibCWswhTIhrL9UJnP-yqnlE_hh6EXNjkQWYb4Ebum3E',
    ),
  );

  /// True when the anon key is a real JWT-ish value (guards against a build
  /// that shipped with an empty define).
  bool get isConfigured => url.isNotEmpty && anonKey.length > 40;
}
