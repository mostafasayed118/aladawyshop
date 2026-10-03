import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fail-closed config (TASK CORE-HARDEN C1): NO committed defaults — a build
/// without the dart-defines must not silently target any backend.
///
/// The test run itself passes NO defines, which is exactly the
/// define-absent case: [SupabaseConfig.fromEnvironment] resolves empty and
/// [SupabaseConfig.resolve] throws. No secrets in this file — fake values
/// only.
void main() {
  test('fromEnvironment carries NO committed defaults (absent -> empty)', () {
    const c = SupabaseConfig.fromEnvironment;
    expect(c.url, isEmpty, reason: 'no SUPABASE_URL define in this test run');
    expect(c.anonKey, isEmpty, reason: 'no SUPABASE_ANON_KEY define');
    expect(c.isConfigured, isFalse);
  });

  test('resolve() THROWS when defines are absent (fail-closed, all modes)', () {
    expect(
      () => SupabaseConfig.resolve(),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('Failing closed'),
        ),
      ),
    );
  });

  test('resolves with obviously-fake define values (no secrets in tests)', () {
    const c = SupabaseConfig(
      url: 'https://fake.example',
      anonKey:
          'fake-anon-key-not-a-real-jwt-0123456789abcdef-0123456789abcdef',
    );
    expect(c.url, 'https://fake.example');
    expect(c.anonKey, isNot(contains('supabase.co')));
    expect(c.isConfigured, isTrue);
  });
}
