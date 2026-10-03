import 'package:adawy_core/adawy_core.dart';

/// Stock `flutter test` compiles WITHOUT defines — exactly the fail-closed
/// composition a bare build sees: `initDI` calls `SupabaseConfig.resolve()`
/// which would throw, so every test that composes config injects this
/// override explicitly (shop pattern: apps/shop_app/test/injection_test.dart,
/// SHOP-PROD 3cdb007). Not a real credential.
const testSupabase = SupabaseConfig(
  url: 'https://test-project.supabase.co',
  anonKey: 'anon-test-key-not-a-real-credential-0123456789abcdef',
);
