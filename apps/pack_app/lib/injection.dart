import 'package:get_it/get_it.dart';

import 'features/admin/data/pack_admin_repository.dart';
import 'features/admin/export/data/archive_xlsx_writer.dart';
import 'features/admin/export/domain/export_quotes_usecase.dart';
import 'features/admin/export/domain/xlsx_writer.dart';
import 'features/builder/data/pack_api_client.dart';
import 'features/builder/data/pack_repository.dart';

final sl = GetIt.instance;

/// Opt into the real backend with `--dart-define=PACK_USE_REMOTE_API=true`;
/// the default stays the demo mock. The choice lives here only — cubits and
/// screens never change.
const _useRemoteApi = bool.fromEnvironment('PACK_USE_REMOTE_API');

Future<void> initDI() async {
  sl.registerLazySingleton<PackRepository>(
    () => _useRemoteApi
        ? RemotePackRepository(PackApiClient())
        : MockPackRepository(),
  );
  sl.registerLazySingleton<PackAdminRepository>(() => PackAdminRepository());
  sl.registerLazySingleton<XlsxWriter>(() => const ArchiveXlsxWriter());
  sl.registerLazySingleton<ExportQuotesUseCase>(
    () => ExportQuotesUseCase(
      repository: sl<PackAdminRepository>(),
      writer: sl<XlsxWriter>(),
    ),
  );
}
