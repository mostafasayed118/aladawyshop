import 'package:get_it/get_it.dart';

import 'features/catalog/presentation/cubit/catalog_cubit.dart';
import 'features/companies/presentation/cubit/companies_cubit.dart';
import 'features/home/presentation/cubit/home_cubit.dart';
import 'features/search/presentation/cubit/search_cubit.dart';
import 'shared/config/app_config.dart';
import 'shared/content/catalog_repository.dart';
import 'shared/content/group_content_repository.dart';

final sl = GetIt.instance;

/// Tenant identity + the offline content loaders + one cubit factory per
/// feature (G2/G3). The chat backend (repositories, cubits) registers here
/// in its own task.
Future<void> initDI() async {
  sl.registerSingleton<AppConfig>(const AppConfig());
  sl.registerLazySingleton<GroupContentRepository>(
      GroupContentRepository.new);
  sl.registerLazySingleton<CatalogRepository>(CatalogRepository.new);
  sl.registerFactory<HomeCubit>(() => HomeCubit(sl()));
  sl.registerFactory<CompaniesCubit>(() => CompaniesCubit(sl()));
  sl.registerFactory<CatalogCubit>(() => CatalogCubit(sl()));
  sl.registerFactory<SearchCubit>(() => SearchCubit(sl(), sl()));
}
