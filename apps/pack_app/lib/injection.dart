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
import 'shared/config/supabase_config.dart';

final sl = GetIt.instance;

/// Opt into the real backend with `--dart-define=PACK_USE_REMOTE_API=true`;
/// the default stays the demo mock. The choice lives here only — cubits and
/// screens never change.
///
/// The admin console (Task 5.7) ALWAYS needs the live backend + a Supabase
/// Auth admin account: there is no mock admin and no PIN anymore.
const _useRemoteApi = bool.fromEnvironment('PACK_USE_REMOTE_API');

Future<void> initDI() async {
  sl.registerLazySingleton<PackRepository>(
    () => _useRemoteApi
        ? RemotePackRepository(PackApiClient())
        : MockPackRepository(),
  );
  sl.registerLazySingleton(SecureStorageService.new);
  sl.registerLazySingleton<SupabaseAuthClient>(() => SupabaseAuthClient(
        dio: Dio(),
        supabaseUrl: SupabaseConfig.fromEnvironment.url,
        anonKey: SupabaseConfig.fromEnvironment.anonKey,
      ));
  sl.registerLazySingleton<PackAdminAuth>(() => SupabasePackAdminAuth(
        authClient: sl<SupabaseAuthClient>(),
        storage: sl<SecureStorageService>(),
      ));
  sl.registerLazySingleton<PackAdminRepository>(() => PackAdminRepository(
        tokenProvider: () => sl<PackAdminAuth>().accessToken(),
      ));
  sl.registerLazySingleton<XlsxWriter>(() => const ArchiveXlsxWriter());
  sl.registerLazySingleton<ExportQuotesUseCase>(
    () => ExportQuotesUseCase(
      repository: sl<PackAdminRepository>(),
      writer: sl<XlsxWriter>(),
    ),
  );
}
