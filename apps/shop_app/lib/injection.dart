import 'dart:io';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:get_it/get_it.dart';
import 'package:path_provider/path_provider.dart';

import 'shared/config/shop_endpoints.dart';
import 'data/database/app_database.dart';
import 'data/repositories/repositories.dart';
import 'data/repositories/product_pull_mapper.dart';
import 'data/database/seed.dart';
import 'features/quote/presentation/cubit/cart_cubit.dart';
import 'features/sync/services/connectivity.dart';
import 'features/quote/services/quote_service.dart';
import 'features/sync/presentation/cubit/sync_cubit.dart';

final sl = GetIt.instance;

/// Composition root — the ONLY place that knows concrete values:
/// tenant slug, demo credentials (DEMO-ONLY, see below), endpoints, DB file.
///
/// Tests pass [dbOverride] (in-memory) so `path_provider` is never touched
/// under `flutter test` (no platform channels there).
Future<void> initDI({AppDatabase? dbOverride}) async {
  // Tenant identity: this binary IS the tenant (multitenancy.md §5).
  final company = CompanyConfig('supplies');
  sl.registerSingleton<CompanyConfig>(company);

  sl.registerLazySingleton(SecureStorageService.new);

  // DEMO-ONLY credentials — same values as the frozen demo gate.
  // Production replaces this literal with `envied` secrets (T13).
  // ignore: avoid_redundant_argument_values — explicit is the point here.
  const authConfig = AuthConfig(
    demoEmail: 'demo@adawygroup.com',
    demoPassword: 'Adawy#2026',
    demoOtp: '123456',
  );
  sl.registerSingleton<AuthConfig>(authConfig);
  sl.registerLazySingleton(
      () => AuthRepository(sl<SecureStorageService>(), sl<AuthConfig>()));
  sl.registerFactory(() => AuthCubit(sl<AuthRepository>(), sl<SecureStorageService>()));

  // Sync stack — every endpoint from config, never hardcoded.
  const endpoints = ShopEndpoints.demo;
  sl.registerSingleton<ShopEndpoints>(endpoints);
  final dio = DioFactory.create(
    company: company,
    secureStorage: sl<SecureStorageService>(),
    baseUrl: endpoints.baseUrl,
  );
  sl.registerSingleton<Dio>(dio);
  sl.registerLazySingleton<SyncTransport>(() => DioSyncTransport(
        dio: sl<Dio>(),
        endpoint: sl<ShopEndpoints>().pushPath,
      ));
  sl.registerLazySingleton<PullTransport>(() => DioPullTransport.withConfig(
        dio: sl<Dio>(),
        endpoint: sl<ShopEndpoints>().pullPath,
        company: sl<CompanyConfig>(),
      ));

  final db = dbOverride ?? AppDatabase(NativeDatabase.createInBackground(await _dbFile()));
  // Registered BOTH ways: SyncSchemaDb for the sync stack (OutboxService /
  // engines take the narrow contract) and AppDatabase for domain repos.
  sl.registerSingleton<SyncSchemaDb>(db);
  sl.registerSingleton<AppDatabase>(db);
  // First launch fills the shelf; no-op afterwards (idempotent). Test
  // harnesses pass dbOverride and seed explicitly, so seeding stays OFF there.
  if (dbOverride == null) {
    await seedSupplies(db, company);
  }
  sl.registerLazySingleton(() => OutboxService(db: sl<SyncSchemaDb>(), company: sl<CompanyConfig>()));
  sl.registerLazySingleton(
      () => SyncEngine(outbox: sl<OutboxService>(), transport: sl<SyncTransport>()));
  sl.registerLazySingleton(
      () => PullEngine(outbox: sl<OutboxService>(), transport: sl<PullTransport>()));
  sl.registerLazySingleton(
      () => ProductRepository(db: sl<AppDatabase>(), company: sl<CompanyConfig>()));
  sl.registerLazySingleton(
      () => QuoteRepository(db: sl<AppDatabase>(), company: sl<CompanyConfig>()));
  sl.registerLazySingleton(
      () => QuoteItemRepository(db: sl<AppDatabase>(), company: sl<CompanyConfig>()));
  sl.registerLazySingleton(() => QuoteService(
        quotes: sl(),
        items: sl(),
        products: sl(),
        outbox: sl(),
        company: sl(),
      ));
  sl.registerFactory(CartCubit.new);
  // Sync UI stack (§8 + §3 triggers). Connectivity is a DEMO-ONLY manual
  // switch until `connectivity_plus` lands (same policy as AuthConfig).
  sl.registerSingleton(ManualConnectivity());
  sl.registerFactory(() => SyncCubit(
        push: sl(),
        pull: sl(),
        outbox: sl(),
        connectivity: sl(),
        productsApply: (records) =>
            applyProductRecords(sl<AppDatabase>(), sl<CompanyConfig>(), records),
      ));
}

Future<File> _dbFile() async {
  final dir = await getApplicationDocumentsDirectory();
  return File('${dir.path}/shop_sync.db');
}
