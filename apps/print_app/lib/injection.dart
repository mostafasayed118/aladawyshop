import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import 'features/builder/data/print_quote_repository.dart';

final sl = GetIt.instance;

/// Opt into the real backend with `--dart-define=PRINT_USE_REMOTE_API=true`
/// — RESERVED, default false: no Remote class exists yet (mock-only phase).
/// When the remote repository lands, the choice lives here only (pack_app
/// pattern: `_useRemoteApi ? Remote…() : Mock…()`); cubits and screens
/// never change.
const _useRemoteApi = bool.fromEnvironment('PRINT_USE_REMOTE_API');

/// Governance §4.3 pattern: the tenant identity and the shared Supabase
/// project come from adawy_core — no config copies, no raw Dio. The
/// interceptor chain (apikey/auth/company/retry) is wired now, so a later
/// remote phase only registers repositories. MOCK-ONLY PHASE: no remote
/// calls are made yet.
///
/// The shared prologue lives in `initCoreDI` (CORE-BOOTSTRAP B2) — this file
/// only registers its result into the app locator and keeps print-specific
/// registrations. Backend configuration arrives ONLY via `--dart-define`
/// (`SupabaseConfig.resolve()` — no defaults, fails closed at boot);
/// tests pass [supabaseOverride] the same way shop passes its
/// `supabaseOverride` (shop_app SHOP-PROD 3cdb007 — mirrors `dbOverride`).
Future<void> initDI({SupabaseConfig? supabaseOverride}) async {
  final core = await initCoreDI('print', supabaseOverride: supabaseOverride);
  sl.registerSingleton<CompanyConfig>(core.company);
  sl.registerLazySingleton<SecureStorageService>(() => core.secureStorage);
  sl.registerSingleton<SupabaseConfig>(core.supabase);
  sl.registerSingleton<Dio>(core.dio);
  // Feature registration stays print-owned. MOCK-ONLY: the DEMO mock is the
  // only [PrintQuoteRepository] implementation — [_useRemoteApi] is read
  // and documented above but does not switch anything yet (fail-safe: a
  // stray flag build still gets the mock, never a crash).
  sl.registerLazySingleton<PrintQuoteRepository>(() {
    assert(
      !_useRemoteApi,
      'PRINT_USE_REMOTE_API has no remote implementation yet (mock-only phase).',
    );
    return MockPrintQuoteRepository();
  });
}
