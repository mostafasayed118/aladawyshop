import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import 'features/admin/data/print_admin_auth.dart';
import 'features/admin/data/print_admin_repository.dart';
import 'features/builder/data/print_api_client.dart';
import 'features/builder/data/print_quote_repository.dart';
import 'features/notifications/data/print_notifications_repository.dart';
import 'features/notifications/presentation/cubit/print_notifications_cubit.dart';

final sl = GetIt.instance;

/// Opt into the real backend with `--dart-define=PRINT_USE_REMOTE_API=true`;
/// the default stays the demo mock. The choice lives here only  cubits and
/// screens never change. Mirrors pack_app's quote wiring; the remote
/// repository rides the shared core seam (PRINT-BACKEND-SEAM).
///
/// The shared prologue lives in `initCoreDI` (CORE-BOOTSTRAP B2)  this file
/// only registers its result into the app locator and keeps print-owned
/// feature registrations. Backend configuration arrives ONLY via
/// `--dart-define` (`SupabaseConfig.resolve()`  no defaults, fails closed
/// at boot); tests pass [supabaseOverride] the same way shop passes its
/// `supabaseOverride` (shop_app SHOP-PROD 3cdb007  mirrors `dbOverride`).
const _useRemoteApi = bool.fromEnvironment('PRINT_USE_REMOTE_API');

Future<void> initDI({SupabaseConfig? supabaseOverride}) async {
  final core = await initCoreDI('print', supabaseOverride: supabaseOverride);
  sl.registerSingleton<CompanyConfig>(core.company);
  sl.registerLazySingleton<SecureStorageService>(() => core.secureStorage);
  sl.registerSingleton<SupabaseConfig>(core.supabase);
  sl.registerSingleton<Dio>(core.dio);
  // Feature registration stays print-owned: mock by default, the real
  // `print-quote` Edge Function when the flag is set.
  sl.registerLazySingleton<PrintQuoteRepository>(
    () => _useRemoteApi
        ? RemotePrintQuoteRepository(
            PrintApiClient(dio: sl<Dio>(), config: core.supabase),
          )
        : MockPrintQuoteRepository(),
  );
  // The admin console (pack Task 5.7 pattern) ALWAYS needs the live backend
  // + a Supabase Auth admin account: there is no mock admin. Row access is
  // the print_quotes_admin_select RLS policy  the client carries no secret.
  sl.registerLazySingleton<SupabaseAuthClient>(
    () => SupabaseAuthClient(
      dio: sl<Dio>(),
      supabaseUrl: sl<SupabaseConfig>().url,
      anonKey: sl<SupabaseConfig>().anonKey,
    ),
  );
  sl.registerLazySingleton<PrintAdminAuth>(
    () => SupabasePrintAdminAuth(
      authClient: sl<SupabaseAuthClient>(),
      storage: sl<SecureStorageService>(),
    ),
  );
  sl.registerLazySingleton<PrintAdminRepository>(
    () => PrintAdminRepository(
      dio: DioFactory.create(
        company: sl<CompanyConfig>(),
        secureStorage: sl<SecureStorageService>(),
        baseUrl: '${sl<SupabaseConfig>().url}/rest/v1',
        apiKey: sl<SupabaseConfig>().anonKey,
      ),
      tokenProvider: () => sl<PrintAdminAuth>().accessToken(),
    ),
  );
  // NOTIF 2B-3: the live-read admin notification inbox  ONE repository
  // (house PostgREST shape, own /rest/v1 Dio mirroring the admin repo
  // above) + ONE cubit lazily shared by the About bell and the pushed
  // /notifications center via BlocProvider.value (a get_it lazySingleton
  // is the single instance). Token rides the SAME PrintAdminAuth
  // accessToken tear-off as the admin repo (line-64 pattern).
  sl.registerLazySingleton<PrintNotificationsRepository>(
    () => PrintNotificationsRepository(
      dio: DioFactory.create(
        company: sl<CompanyConfig>(),
        secureStorage: sl<SecureStorageService>(),
        baseUrl: '${sl<SupabaseConfig>().url}/rest/v1',
        apiKey: sl<SupabaseConfig>().anonKey,
      ),
      tokenProvider: () => sl<PrintAdminAuth>().accessToken(),
    ),
  );
  sl.registerLazySingleton<PrintNotificationsCubit>(
    () =>
        PrintNotificationsCubit(repository: sl<PrintNotificationsRepository>()),
  );
}
