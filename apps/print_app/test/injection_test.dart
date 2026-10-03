import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:print_app/injection.dart';

/// APP-CONFIG-MIGRATE M3: print's composition root resolves the backend
/// config fail-closed (CORE-HARDEN C1) — a boot without the SUPABASE_URL /
/// SUPABASE_ANON_KEY dart-defines throws instead of silently pointing at an
/// empty host (shop pattern: apps/shop_app/test/injection_test.dart,
/// SHOP-PROD 3cdb007).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('boot without defines throws (fail-closed)', () {
    addTearDown(sl.reset);
    // Stock `flutter test` compiles WITHOUT defines — exactly what a bare
    // build sees: initDI MUST throw instead of composing an empty config.
    expect(() => initDI(), throwsStateError);
  });

  test('composition with an injected override wires the config', () async {
    await initDI(
      supabaseOverride: const SupabaseConfig(
        url: 'https://test-project.supabase.co',
        anonKey: 'anon-test-key-not-a-real-credential-0123456789abcdef',
      ),
    );
    addTearDown(sl.reset);
    expect(sl<SupabaseConfig>().isConfigured, isTrue);
    expect(sl<SupabaseConfig>().url, 'https://test-project.supabase.co');
    expect(sl<Dio>(), isNotNull);
  });
}
