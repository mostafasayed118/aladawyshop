import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

final sl = GetIt.instance;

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
}
