import 'package:dio/dio.dart';

import '../net/company_config.dart';
import '../net/dio_factory.dart';
import '../net/supabase_config.dart';
import '../security/secure_storage_service.dart';

/// The wired set produced by [initCoreDI] — everything a company app's
/// composition root needs from adawy_core before its feature-specific
/// registrations begin.
///
/// adawy_core deliberately stays get_it-free: the locator is owned by each
/// app, so the caller registers this set into its own `sl` (registration
/// style stays app-owned — e.g. print keeps `registerLazySingleton` for
/// [SecureStorageService]).
class CoreDI {
  const CoreDI({
    required this.company,
    required this.secureStorage,
    required this.supabase,
    required this.dio,
  });

  final CompanyConfig company;
  final SecureStorageService secureStorage;
  final SupabaseConfig supabase;
  final Dio dio;
}

/// Shared boot prologue for every company app (CORE-BOOTSTRAP B1): the
/// print/pack prologues were identical-verbatim — this is their single
/// source of truth.
///
/// Performs exactly what each app did inline today:
/// 1. [CompanyConfig] tenant identity (multitenancy.md §5 — this binary IS
///    the tenant; a non-slug id throws at startup).
/// 2. [SecureStorageService] (platform keystore/keychain facade).
/// 3. [SupabaseConfig] — backend configuration arrives ONLY via
///    `--dart-define` ([SupabaseConfig.resolve] — no defaults, fails closed
///    at boot); tests pass [supabaseOverride] the same way shop passes its
///    `supabaseOverride` (shop_app SHOP-PROD 3cdb007 — mirrors `dbOverride`).
///    The override seam is load-bearing for tests — preserved EXACTLY.
/// 4. [DioFactory.create] — single Dio with the shared interceptor chain
///    (apikey/auth/company/retry), pointed at the Supabase Edge Functions
///    base URL.
///
/// Returns the wired set; the app then registers it into its own locator.
Future<CoreDI> initCoreDI(
  String companyId, {
  SupabaseConfig? supabaseOverride,
}) async {
  final company = CompanyConfig(companyId);
  final secureStorage = SecureStorageService();
  final supabase = supabaseOverride ?? SupabaseConfig.resolve();
  final dio = DioFactory.create(
    company: company,
    secureStorage: secureStorage,
    baseUrl: '${supabase.url}/functions/v1',
    apiKey: supabase.anonKey,
  );
  return CoreDI(
    company: company,
    secureStorage: secureStorage,
    supabase: supabase,
    dio: dio,
  );
}
