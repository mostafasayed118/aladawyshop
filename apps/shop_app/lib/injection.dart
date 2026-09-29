import 'dart:io';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:get_it/get_it.dart';
import 'package:path_provider/path_provider.dart';

import 'config.dart';

final sl = GetIt.instance;

/// Composition root — the ONLY place that knows concrete values:
/// tenant slug, demo credentials (DEMO-ONLY, see below), endpoints, DB file.
///
/// Tests pass [dbOverride] (in-memory) so `path_provider` is never touched
/// under `flutter test` (no platform channels there).
Future<void> initDI({SyncDb? dbOverride}) async {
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

  final db = dbOverride ?? SyncDb(NativeDatabase.createInBackground(await _dbFile()));
  sl.registerSingleton<SyncDb>(db);
  sl.registerLazySingleton(() => OutboxService(db: sl<SyncDb>(), company: sl<CompanyConfig>()));
  sl.registerLazySingleton(
      () => SyncEngine(outbox: sl<OutboxService>(), transport: sl<SyncTransport>()));
  sl.registerLazySingleton(
      () => PullEngine(outbox: sl<OutboxService>(), transport: sl<PullTransport>()));
}

Future<File> _dbFile() async {
  final dir = await getApplicationDocumentsDirectory();
  return File('${dir.path}/shop_sync.db');
}
