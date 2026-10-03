import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// CORE-BOOTSTRAP B1: initCoreDI is the print/pack prologue extracted —
/// fail-closed config resolution, override seam, wired interceptor chain.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('boot without defines and without override throws (fail-closed)', () {
    // Stock `flutter test` compiles WITHOUT defines — exactly what a bare
    // build sees: initCoreDI MUST throw instead of composing an empty config.
    expect(
      () => initCoreDI('print'),
      throwsStateError,
    );
  });

  test('override seam wires the injected config', () async {
    const override = SupabaseConfig(
      url: 'https://test-project.supabase.co',
      anonKey: 'anon-test-key-not-a-real-credential-0123456789abcdef',
    );
    final core = await initCoreDI('print', supabaseOverride: override);
    expect(core.supabase, same(override));
    expect(core.supabase.isConfigured, isTrue);
    expect(core.company.companyId, 'print');
    expect(core.secureStorage, isNotNull);
  });

  test('non-slug companyId throws at startup (typo fails fast)', () {
    expect(
      () => initCoreDI('Print'),
      throwsArgumentError,
    );
    expect(
      () => initCoreDI(''),
      throwsArgumentError,
    );
  });

  test('dio carries the Edge Functions base URL from the config', () async {
    const override = SupabaseConfig(
      url: 'https://test-project.supabase.co',
      anonKey: 'anon-test-key-not-a-real-credential-0123456789abcdef',
    );
    final core = await initCoreDI('pack', supabaseOverride: override);
    expect(
      core.dio.options.baseUrl,
      'https://test-project.supabase.co/functions/v1',
    );
  });
}
