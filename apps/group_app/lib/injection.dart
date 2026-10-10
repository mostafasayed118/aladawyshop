import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import 'features/auth/data/chat_auth_boundary.dart';
import 'features/auth/data/chat_auth_gateway.dart';
import 'features/auth/data/staff_directory_repository.dart';
import 'features/auth/presentation/cubit/chat_auth_cubit.dart';
import 'features/auth/presentation/cubit/staff_directory_cubit.dart';
import 'features/catalog/presentation/cubit/catalog_cubit.dart';
import 'features/chat/data/chat_cache.dart';
import 'features/chat/data/chat_database.dart';
import 'features/chat/data/chat_send_transport.dart';
import 'features/chat/data/realtime/chat_realtime_service.dart';
import 'features/chat/data/realtime/chat_realtime_socket.dart';
import 'features/chat/data/thread_actions_transport.dart';
import 'features/chat/presentation/cubit/chat_send_cubit.dart';
import 'features/chat/presentation/cubit/chat_session_controller.dart';
import 'features/chat/presentation/cubit/thread_actions_cubit.dart';
import 'features/companies/presentation/cubit/companies_cubit.dart';
import 'features/home/presentation/cubit/home_cubit.dart';
import 'features/notifications/data/notifications_cache.dart';
import 'features/notifications/data/notifications_realtime_service.dart';
import 'features/notifications/data/notifications_repository.dart';
import 'features/notifications/data/realtime/notifications_realtime_socket.dart';
import 'features/notifications/presentation/cubit/notifications_cubit.dart';
import 'features/search/presentation/cubit/search_cubit.dart';
import 'shared/config/app_config.dart';
import 'shared/content/catalog_repository.dart';
import 'shared/content/group_content_repository.dart';

final sl = GetIt.instance;

/// Customer auth has NO demo fallback: group_app talks to real Supabase Auth
/// from day one (G4a). The empty demo credentials make AuthRepository's
/// offline demo gate inert — the gateway additionally detects its failure
/// code (AuthErrorCode.networkFallback) and maps it to a network error so no
/// demo session can ever start.
const _chatAuthConfig = AuthConfig(
  demoEmail: 'demo@adawygroup.com',
  demoPassword: '',
  demoOtp: '',
);

/// Tenant identity + offline content loaders (G2/G3) + G4a auth/chat stack:
/// shared Supabase auth (adawy_auth via a thin boundary seam), staff
/// directory, Drift chat cache and the realtime pipe. supabase_flutter stays
/// banned repo-wide — the realtime client is standalone `realtime_client`.
///
/// Backend configuration arrives ONLY via `--dart-define`
/// (`SupabaseConfig.resolve()` — no defaults, fails closed at boot);
/// tests pass [supabaseOverride] the same way shop passes its
/// `supabaseOverride` (shop_app SHOP-PROD 3cdb007 — mirrors `dbOverride`).
Future<void> initDI({SupabaseConfig? supabaseOverride}) async {
  final config = supabaseOverride ?? SupabaseConfig.resolve();
  sl.registerSingleton<AppConfig>(const AppConfig());
  sl.registerSingleton<SupabaseConfig>(config);
  sl.registerLazySingleton<SecureStorageService>(SecureStorageService.new);
  sl.registerLazySingleton<Dio>(
    () => DioFactory.create(
      company: CompanyConfig(sl<AppConfig>().companyId),
      secureStorage: sl(),
      apiKey: sl<SupabaseConfig>().anonKey,
      baseUrl: sl<SupabaseConfig>().url,
    ),
  );
  sl.registerLazySingleton(
    () => SupabaseAuthClient(
      dio: sl(),
      supabaseUrl: sl<SupabaseConfig>().url,
      anonKey: sl<SupabaseConfig>().anonKey,
    ),
  );
  // Content (unchanged).
  sl.registerLazySingleton<GroupContentRepository>(GroupContentRepository.new);
  sl.registerLazySingleton<CatalogRepository>(CatalogRepository.new);
  sl.registerFactory<HomeCubit>(() => HomeCubit(sl()));
  sl.registerFactory<CompaniesCubit>(() => CompaniesCubit(sl()));
  sl.registerFactory<CatalogCubit>(() => CatalogCubit(sl()));
  sl.registerFactory<SearchCubit>(() => SearchCubit(sl(), sl()));
  // G4a: auth boundary (storage + Supabase Auth) -> shared repository ->
  // gateway seam consumed by ChatAuthCubit.
  sl.registerLazySingleton<ChatAuthBoundary>(
    () => SupabaseChatAuthBoundary(authClient: sl(), secureStorage: sl()),
  );
  sl.registerLazySingleton<AuthRepository>(
    () => AuthRepository(sl(), _chatAuthConfig, null, sl<SupabaseAuthClient>()),
  );
  sl.registerLazySingleton<ChatAuthGateway>(
    () => AuthRepositoryChatAuthGateway(
      sharedRepository: sl(),
      sessionBoundary: sl(),
    ),
  );
  sl.registerLazySingleton<ChatAuthCubit>(() => ChatAuthCubit(sl()));
  sl.registerLazySingleton<StaffDirectoryRepository>(
    () => SupabaseStaffDirectoryRepository(dio: sl()),
  );
  sl.registerLazySingleton<StaffDirectoryCubit>(
    () => StaffDirectoryCubit(sl()),
  );
  // G4a: chat cache (file DB — survives restarts) + realtime service.
  sl.registerLazySingleton<ChatDatabase>(() => openChatDatabase());
  sl.registerLazySingleton<ChatCache>(() => ChatCache(sl<ChatDatabase>()));
  sl.registerLazySingleton<ChatRealtimeService>(
    () => ChatRealtimeService(
      socket: SupabaseRealtimeSocket(
        supabaseUrl: sl<SupabaseConfig>().url,
        anonKey: sl<SupabaseConfig>().anonKey,
      ),
      cache: sl<ChatCache>(),
    ),
  );
  // G4-HARDEN: the realtime lifecycle owner — the chat page State only
  // sends intents (customer/staff/dispose); the controller resolves the
  // token via the ChatAuthBoundary seam and drives the service.
  sl.registerLazySingleton<ChatSessionController>(
    () => ChatSessionController(
      service: sl(),
      boundary: sl<ChatAuthBoundary>(),
      auth: sl<ChatAuthCubit>(),
      staffDirectory: sl<StaffDirectoryCubit>(),
    ),
  );
  // G4b-WIRE: the composer's DEFAULT send path — the real edge-function
  // transport. MockChatSendGateway stays a test-only fake (test/fakes/).
  sl.registerLazySingleton<ChatSendGateway>(
    () => SupabaseChatSendGateway(
      dio: sl(),
      anonKey: sl<SupabaseConfig>().anonKey,
      authBoundary: sl<ChatAuthBoundary>(),
    ),
  );
  // G4b-STAFF-REAL: the staff queue's DEFAULT actions path — the real
  // RLS-guarded PostgREST transport (conversations_staff_update enforces
  // admin/manager server-side). MockThreadActionsGateway stays a test-only
  // fake (test/fakes/).
  sl.registerLazySingleton<ThreadActionsGateway>(
    () => SupabaseThreadActionsGateway(
      dio: sl(),
      anonKey: sl<SupabaseConfig>().anonKey,
      authBoundary: sl<ChatAuthBoundary>(),
    ),
  );
  // NOTIF 2B-1: the group notifications data layer — PostgREST sync + RPC
  // read receipt + Drift cache mirror + realtime feed (live badge without
  // polling). Socket/config from the SAME SupabaseConfig every other
  // transport reads; auth rides the ChatAuthBoundary tear-offs (functions,
  // not the storage object).
  sl.registerLazySingleton<NotificationsRealtimeSocket>(
    () => SupabaseNotificationsSocket(
      supabaseUrl: sl<SupabaseConfig>().url,
      anonKey: sl<SupabaseConfig>().anonKey,
    ),
  );
  sl.registerLazySingleton(() => NotificationsCache(sl<ChatDatabase>()));
  sl.registerLazySingleton<NotificationsTransport>(
    () => DioNotificationsTransport(
      dio: sl<Dio>(),
      // Same values the transport's local consts held before DEDUP-A1 moved
      // it to adawy_core (parameterized canonical) — injected now.
      endpoint: '/rest/v1/notifications',
      rpcEndpoint: '/rest/v1/rpc/mark_notifications_read',
      anonKey: sl<SupabaseConfig>().anonKey,
    ),
  );
  sl.registerLazySingleton(
    () => NotificationsRepository(
      transport: sl<NotificationsTransport>(),
      cache: sl<NotificationsCache>(),
      resolveToken: sl<ChatAuthBoundary>().accessToken,
      resolveUid: () async =>
          (await sl<ChatAuthBoundary>().identity())?.userId,
    ),
  );
  sl.registerLazySingleton(
    () => NotificationsRealtimeService(
      socket: sl<NotificationsRealtimeSocket>(),
      cache: sl<NotificationsCache>(),
    ),
  );
  sl.registerFactory(
    () => NotificationsCubit(
      repository: sl<NotificationsRepository>(),
      realtime: sl<NotificationsRealtimeService>(),
      resolveUid: () async =>
          (await sl<ChatAuthBoundary>().identity())?.userId,
      resolveToken: sl<ChatAuthBoundary>().accessToken,
    ),
  );
}
