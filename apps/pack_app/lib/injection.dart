import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import 'features/admin/data/pack_admin_auth.dart';
import 'features/admin/data/pack_admin_repository.dart';
import 'features/admin/export/data/archive_xlsx_writer.dart';
import 'features/admin/export/domain/export_quotes_usecase.dart';
import 'features/admin/export/domain/xlsx_writer.dart';
import 'features/builder/data/pack_api_client.dart';
import 'features/builder/data/pack_repository.dart';
import 'features/contact/data/contact_repository.dart';
import 'features/contact/data/remote_contact_repository.dart';

final sl = GetIt.instance;

/// Opt into the real backend with `--dart-define=PACK_USE_REMOTE_API=true`;
/// the default stays the demo mock. The choice lives here only — cubits and
/// screens never change.
///
/// The admin console (Task 5.7) ALWAYS needs the live backend + a Supabase
/// Auth admin account: there is no mock admin and no PIN anymore.
///
/// Backend configuration arrives ONLY via `--dart-define`
/// (`SupabaseConfig.resolve()` — no defaults, fails closed at boot);
/// tests pass [supabaseOverride] the same way shop passes its
/// `supabaseOverride` (shop_app SHOP-PROD 3cdb007 — mirrors `dbOverride`).
const _useRemoteApi = bool.fromEnvironment('PACK_USE_REMOTE_API');

Future<void> initDI({SupabaseConfig? supabaseOverride}) async {
  // Tenant identity: this binary IS the tenant (multitenancy.md §5).
  final company = CompanyConfig('pack');
  sl.registerSingleton<CompanyConfig>(company);
  sl.registerLazySingleton(SecureStorageService.new);
  final supabase = supabaseOverride ?? SupabaseConfig.resolve();
  sl.registerSingleton<SupabaseConfig>(supabase);
  // Single Dio with the shared interceptor chain (apikey/auth/company/retry).
  // Previously bare Dio() here + in PackApiClient/PackAdminRepository skipped
  // every interceptor — same project, two networking behaviors.
  final dio = DioFactory.create(
    company: company,
    secureStorage: sl<SecureStorageService>(),
    baseUrl: '${supabase.url}/functions/v1',
    apiKey: supabase.anonKey,
  );
  sl.registerSingleton<Dio>(dio);
  sl.registerLazySingleton<PackRepository>(
    () => _useRemoteApi
        ? RemotePackRepository(PackApiClient(dio: sl<Dio>(), config: supabase))
        : MockPackRepository(),
  );
  // Contact form: live-first — the deployed `pack-contact` backend is the
  // default; tests/demo opt back into the mock with
  // --dart-define=PACK_USE_CONTACT_MOCK=true. Mirrors the quote repo
  // wiring above (inverted polarity).
  const useContactMock = bool.fromEnvironment('PACK_USE_CONTACT_MOCK');
  sl.registerLazySingleton<ContactRepository>(
    () => useContactMock
        ? MockContactRepository()
        : RemoteContactRepository(
            PackContactApiClient(dio: sl<Dio>(), config: supabase),
          ),
  );
  sl.registerLazySingleton<SupabaseAuthClient>(
    () => SupabaseAuthClient(
      dio: sl<Dio>(),
      supabaseUrl: sl<SupabaseConfig>().url,
      anonKey: sl<SupabaseConfig>().anonKey,
    ),
  );
  sl.registerLazySingleton<PackAdminAuth>(
    () => SupabasePackAdminAuth(
      authClient: sl<SupabaseAuthClient>(),
      storage: sl<SecureStorageService>(),
    ),
  );
  sl.registerLazySingleton<PackAdminRepository>(
    () => PackAdminRepository(
      dio: DioFactory.create(
        company: sl<CompanyConfig>(),
        secureStorage: sl<SecureStorageService>(),
        baseUrl: '${sl<SupabaseConfig>().url}/rest/v1',
        apiKey: sl<SupabaseConfig>().anonKey,
      ),
      tokenProvider: () => sl<PackAdminAuth>().accessToken(),
    ),
  );
  sl.registerLazySingleton<XlsxWriter>(() => const ArchiveXlsxWriter());
  sl.registerLazySingleton<ExportQuotesUseCase>(
    () => ExportQuotesUseCase(
      repository: sl<PackAdminRepository>(),
      writer: sl<XlsxWriter>(),
    ),
  );
}
