import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

final sl = GetIt.instance;

/// Governance §4.3 pattern (mirrors pack_app): the tenant identity and the
/// shared Supabase project come from adawy_core — no config copies, no raw
/// Dio. The interceptor chain (apikey/auth/company/retry) is wired now, so
/// a later remote phase only registers repositories. MOCK-ONLY PHASE: no
/// remote calls are made yet.
///
/// Backend configuration arrives ONLY via `--dart-define`
/// (`SupabaseConfig.resolve()` — no defaults, fails closed at boot);
/// tests pass [supabaseOverride] the same way shop passes its
/// `supabaseOverride` (shop_app SHOP-PROD 3cdb007 — mirrors `dbOverride`).
Future<void> initDI({SupabaseConfig? supabaseOverride}) async {
  // Tenant identity: this binary IS the tenant (multitenancy.md §5).
  final company = CompanyConfig('print');
  sl.registerSingleton<CompanyConfig>(company);
  sl.registerLazySingleton(SecureStorageService.new);
  final supabase = supabaseOverride ?? SupabaseConfig.resolve();
  sl.registerSingleton<SupabaseConfig>(supabase);
  // Single Dio with the shared interceptor chain (apikey/auth/company/retry).
  final dio = DioFactory.create(
    company: company,
    secureStorage: sl<SecureStorageService>(),
    baseUrl: '${supabase.url}/functions/v1',
    apiKey: supabase.anonKey,
  );
  sl.registerSingleton<Dio>(dio);
}
