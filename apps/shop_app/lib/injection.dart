import 'dart:async';
import 'dart:io';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:path_provider/path_provider.dart';

import 'shared/config/shop_endpoints.dart';
import 'shared/config/shop_supabase_config.dart';
import 'shared/auth/shop_auth_uid.dart';
import 'shared/locale/locale_cubit.dart';
import 'shared/theme/theme_cubit.dart';
import 'data/database/app_database.dart';
import 'data/repositories/repositories.dart';
import 'data/repositories/cart_draft_repository.dart';
import 'data/repositories/product_pull_mapper.dart';
import 'data/repositories/quote_pull_applier.dart';
import 'data/database/seed.dart';
import 'features/quote/presentation/cubit/cart_cubit.dart';
import 'features/quote/services/coupon_catalog.dart';
import 'features/rating/review_prompter.dart';
import 'features/version/data/min_version_transport.dart';
import 'features/version/store_launcher.dart';
import 'features/version/version_gate.dart';
import 'features/notifications/data/fcm_message_service.dart';
import 'features/notifications/data/fcm_registration_service.dart';
import 'features/notifications/data/fcm_token_transport.dart';
import 'features/notifications/data/notifications_cache.dart';
import 'features/notifications/data/notifications_realtime_service.dart';
import 'features/notifications/data/notifications_repository.dart';
import 'features/notifications/data/realtime/notifications_realtime_socket.dart';
import 'features/notifications/presentation/cubit/notifications_cubit.dart';
import 'features/sync/services/connectivity.dart';
import 'features/sync/services/connectivity_plus_source.dart';
import 'features/sync/services/quotes_pull_transport.dart';
import 'features/quote/services/quote_lifecycle_service.dart';
import 'features/quote/services/quote_lifecycle_transport.dart';
import 'features/quote/services/quote_service.dart';
import 'features/quote/services/most_ordered_query.dart';
import 'features/sync/presentation/cubit/sync_cubit.dart';

final sl = GetIt.instance;

/// Composition root  the ONLY place that knows concrete values:
/// tenant slug, endpoints, DB file.
///
/// Backend configuration arrives ONLY via `--dart-define`
/// (`ShopSupabaseConfig.resolve()`  no defaults, fails closed at boot);
/// tests pass [supabaseOverride] the same way they pass [dbOverride].
/// Demo-gate autofill credentials are define-injected (SHOP_DEMO_*),
/// empty by default  the Supabase client is the real sign-in path.
///
/// Tests pass [dbOverride] (in-memory) so `path_provider` is never touched
/// under `flutter test` (no platform channels there).
Future<void> initDI({
  AppDatabase? dbOverride,
  SupabaseConfig? supabaseOverride,
}) async {
  _registerAuthAndNetwork(supabaseOverride);
  await _registerDataStack(
    dbOverride,
    sl<CompanyConfig>(),
    sl<ShopEndpoints>(),
  );
  await _registerNotificationsAndSync();
}

void _registerAuthAndNetwork(SupabaseConfig? supabaseOverride) {
  // Tenant identity: this binary IS the tenant (multitenancy.md §5).
  final company = CompanyConfig('supplies');
  sl.registerSingleton<CompanyConfig>(company);

  sl.registerLazySingleton(SecureStorageService.new);

  // Demo-gate autofill credentials  define-injected (SHOP_DEMO_EMAIL /
  // SHOP_DEMO_PASSWORD / SHOP_DEMO_OTP), EMPTY by default: a stock build
  // autofills nothing (fail-closed, prod-composition). The literals live
  // only in the operator's gitignored `.env`; never commit them.
  const authConfig = AuthConfig(
    demoEmail: String.fromEnvironment('SHOP_DEMO_EMAIL'),
    demoPassword: String.fromEnvironment('SHOP_DEMO_PASSWORD'),
    demoOtp: String.fromEnvironment('SHOP_DEMO_OTP'),
  );
  sl.registerSingleton<AuthConfig>(authConfig);
  // PASSKEY-AUTH: the WebAuthn ceremony seam  the REAL plugin impl in
  // production; tests inject a fake at the repository/cubit level instead
  // (zero platform channels there). The plugin impl fails safe on
  // non-Android/iOS platforms (isSupported() = false, no channel touched).
  sl.registerLazySingleton<PasskeyAuthenticator>(
    () => PluginPasskeyAuthenticator(),
  );
  sl.registerLazySingleton(
    () => AuthRepository(
      sl<SecureStorageService>(),
      sl<AuthConfig>(),
      null, // LocalAuthentication default
      sl<SupabaseAuthClient>(), // real sign-in; demo gate is the fallback
      sl<PasskeyAuthenticator>(), // passkey ceremony seam (positional-last)
    ),
  );
  sl.registerFactory(
    () => AuthCubit(sl<AuthRepository>(), sl<SecureStorageService>()),
  );

  // CATALOG-UX round 4: the AR/EN switcher  one cubit drives MaterialApp's
  // locale; the choice persists per device (fail-closed shared prefs).
  sl.registerLazySingleton(
    () => LocaleCubit(store: const SharedPrefsLocaleStore()),
  );

  // SHOP-D1: the theme switcher  one cubit drives MaterialApp's themeMode
  // (system/light/dark); the choice persists per device (fail-closed
  // shared prefs, same contract as the locale store above).
  sl.registerLazySingleton(
    () => ThemeCubit(store: const SharedPrefsThemeModeStore()),
  );

  // Sync stack  every endpoint from config, never hardcoded. The Supabase
  // config is resolved from dart-defines (fails closed when missing) and
  // the endpoints base URL comes FROM it; the anon key rides the Dio
  // `apikey` header; Supabase rejects requests without it.
  final supabase = supabaseOverride ?? ShopSupabaseConfig.resolve();
  sl.registerSingleton<SupabaseConfig>(supabase);
  final endpoints = ShopEndpoints.supabase(supabase.url);
  sl.registerSingleton<ShopEndpoints>(endpoints);
  // AUTH-CYCLE G2: the auth client wraps THE app dio  built inside
  // DioFactory.create via the builder (the dio must exist first; the client
  // only needs the instance, and the interceptor chain is attached right
  // after)  so the interceptor's single-flight refresh retry re-runs the
  // FULL chain (apikey + company headers re-applied). Registered eagerly as
  // the SAME instance the interceptor holds. onSessionDead rides the
  // [SessionDeadHub] below: the cubit does not exist yet (app.dart's
  // provider creates it after the dio), so the interceptor gets a stable
  // closure and app.dart points the hub at the live cubit at create time.
  final sessionDeadHub = SessionDeadHub();
  late final SupabaseAuthClient authClient;
  final dio = DioFactory.create(
    company: company,
    secureStorage: sl<SecureStorageService>(),
    baseUrl: endpoints.baseUrl,
    apiKey: supabase.anonKey,
    authClientBuilder: (dio) => authClient = SupabaseAuthClient(
      dio: dio,
      supabaseUrl: supabase.url,
      anonKey: supabase.anonKey,
    ),
    onSessionDead: sessionDeadHub.fire,
  );
  sl.registerSingleton<Dio>(dio);
  sl.registerSingleton<SupabaseAuthClient>(authClient);
  sl.registerSingleton<SessionDeadHub>(sessionDeadHub);

  sl.registerLazySingleton<SyncTransport>(
    () => DioSyncTransport(
      dio: sl<Dio>(),
      endpoint: sl<ShopEndpoints>().pushPath,
    ),
  );
  // Pull goes through the Postgres RPC (POST /rest/v1/rpc/<fn>): the function
  // pages on the composite `(updated_at, id)` cursor server-side.
  sl.registerLazySingleton<PullTransport>(
    () => DioRpcPullTransport.withConfig(
      dio: sl<Dio>(),
      endpoint: sl<ShopEndpoints>().pullPath,
      company: sl<CompanyConfig>(),
    ),
  );
  // SECOND pull pair (TASK QUOTES-PULL): the quotes table straight from
  // PostgREST (no read RPC exists). Named registrations so both engine
  // pairs coexist; the unnamed pair above stays the products default.
  sl.registerLazySingleton<PullTransport>(
    () => DioQuotesPullTransport.withConfig(
      dio: sl<Dio>(),
      endpoint: sl<ShopEndpoints>().quotesPath,
      company: sl<CompanyConfig>(),
    ),
    instanceName: 'quotesPull',
  );
  sl.registerLazySingleton(
    () => PullEngine(
      outbox: sl<OutboxService>(),
      transport: sl<PullTransport>(instanceName: 'quotesPull'),
    ),
    instanceName: 'quotesPull',
  );

  // Auth-uid seam for quote owner attribution (offline JWT decode).
  sl.registerLazySingleton(
    () => ShopAuthUid.fromStorage(sl<SecureStorageService>()),
  );
}

Future<void> _registerDataStack(
  AppDatabase? dbOverride,
  CompanyConfig company,
  ShopEndpoints endpoints,
) async {
  final db =
      dbOverride ??
      AppDatabase(NativeDatabase.createInBackground(await _dbFile()));
  // Registered BOTH ways: SyncSchemaDb for the sync stack (OutboxService /
  // engines take the narrow contract) and AppDatabase for domain repos.
  sl.registerSingleton<SyncSchemaDb>(db);
  sl.registerSingleton<AppDatabase>(db);
  // First launch fills the shelf; no-op afterwards (idempotent). Test
  // harnesses pass dbOverride and seed explicitly, so seeding stays OFF there.
  if (dbOverride == null) {
    await seedSupplies(db, company);
  }
  sl.registerLazySingleton(
    () => OutboxService(db: sl<SyncSchemaDb>(), company: sl<CompanyConfig>()),
  );
  sl.registerLazySingleton(
    () =>
        SyncEngine(outbox: sl<OutboxService>(), transport: sl<SyncTransport>()),
  );
  sl.registerLazySingleton(
    () =>
        PullEngine(outbox: sl<OutboxService>(), transport: sl<PullTransport>()),
  );
  sl.registerLazySingleton(
    () =>
        ProductRepository(db: sl<AppDatabase>(), company: sl<CompanyConfig>()),
  );
  sl.registerLazySingleton(
    () => QuoteRepository(db: sl<AppDatabase>(), company: sl<CompanyConfig>()),
  );
  sl.registerLazySingleton(
    () => QuoteItemRepository(
      db: sl<AppDatabase>(),
      company: sl<CompanyConfig>(),
    ),
  );
  // SHOP-PERF P4: the most-ordered strip's orchestration  quote-history
  // reads rank in quote/services, never in the catalog widget.
  sl.registerLazySingleton(() => MostOrderedQuery(quotes: sl(), items: sl()));
  sl.registerLazySingleton(
    () => QuoteService(
      quotes: sl(),
      items: sl(),
      products: sl(),
      outbox: sl(),
      company: sl(),
      resolveUid: sl<ShopAuthUid>().uid,
    ),
  );
  // QUOTES-LIFECYCLE: silent status read-back on history-page open  DIRECT
  // PostgREST GET (`quotes_owner_read` RLS), member JWT from the auth seam.
  sl.registerLazySingleton<QuoteLifecycleTransport>(
    () => DioQuoteLifecycleTransport(
      dio: sl<Dio>(),
      endpoint: sl<ShopEndpoints>().quotesPath,
      anonKey: sl<SupabaseConfig>().anonKey,
    ),
  );
  sl.registerLazySingleton(
    () => QuoteLifecycleService(
      quotes: sl<QuoteRepository>(),
      transport: sl<QuoteLifecycleTransport>(),
      resolveToken: sl<ShopAuthUid>().memberJwt,
    ),
  );
  // S-15 G1: draft-cart durability  device-local table + fresh-shelf
  // resolver handed to every CartCubit (restore at shell boot, debounced
  // saves, post-submit clear).
  sl.registerLazySingleton<CartDraftStore>(
    () => DriftCartDraftStore(sl<AppDatabase>()),
  );
  // SHOP-CLOSE-LOOP: the SERVER coupon catalog  PostgREST GET with the
  // member JWT (silent-empty on any failure); the cart validates applies
  // against it (the demo catalog is a test fixture now).
  sl.registerLazySingleton<DioCouponCatalog>(
    () => DioCouponCatalog(
      dio: sl<Dio>(),
      endpoint: sl<ShopEndpoints>().couponsPath,
      anonKey: sl<SupabaseConfig>().anonKey,
      resolveToken: sl<ShopAuthUid>().memberJwt,
      companyId: sl<CompanyConfig>().companyId,
    ),
  );
  sl.registerFactory(
    () => CartCubit(
      drafts: sl<CartDraftStore>(),
      products: sl<ProductRepository>(),
      quotes: sl<QuoteService>(),
      couponCatalog: sl<DioCouponCatalog>().fetch,
    ),
  );
  // TIPS-2: the rating pre-screen's native-review seam  the ONLY
  // construction site of the real in_app_review impl (plugin-backed code
  // behind an injectable seam; tests never construct it, they fake
  // [ReviewPrompter] outright).
  sl.registerLazySingleton<ReviewPrompter>(() => InAppReviewPrompter());
  // TIPS-4 force-update: the server-driven minimum-version gate. The read
  // mirrors the notifications transport's wire shape with the ANON posture:
  // R-FIX-7  a DEDICATED BARE Dio (NO interceptors) carries this request,
  // because the shared Dio's AuthInterceptor attaches
  // `Authorization: Bearer <jwt>` to EVERY request (core, read-only), so a
  // background version check would ride the member JWT and could even
  // participate in session-dead handling on an expired token. The
  // documented "apikey only, NO member JWT" posture is now TRUE: the
  // transport supplies the apikey per request; the endpoint carries its own
  // /rest/v1 prefix; the transport's 8s cap owns the timeout. The launcher
  // is the Android store channel (MainActivity.kt). The gate is an
  // app-lifetime singleton: its ValueNotifier outlives home remounts and
  // load() is single-shot per app start.
  // Android-only emission (Platform.isAndroid, FCM precedent).
  sl.registerLazySingleton<MinVersionTransport>(() {
    final anonDio = Dio(BaseOptions(baseUrl: endpoints.baseUrl));
    return DioMinVersionTransport(
      dio: anonDio,
      endpoint: sl<ShopEndpoints>().minVersionsPath,
      anonKey: sl<SupabaseConfig>().anonKey,
    );
  });
  sl.registerLazySingleton<UpdateLauncher>(
    () => const PlatformUpdateLauncher(),
  );
  sl.registerLazySingleton(
    () => VersionGate(
      transport: sl<MinVersionTransport>(),
      launcher: sl<UpdateLauncher>(),
      isAndroid: Platform.isAndroid,
    ),
  );
}

Future<void> _registerNotificationsAndSync() async {
  // NOTIF N-DATA: the notifications data layer  PostgREST sync + RPC read
  // receipt + Drift cache mirror + realtime feed (live badge without
  // polling). Socket/config from the SAME SupabaseConfig every other
  // transport reads; auth rides the ShopAuthUid tear-offs (functions, not
  // the storage object).
  sl.registerLazySingleton<NotificationsRealtimeSocket>(
    () => SupabaseNotificationsSocket(
      supabaseUrl: sl<SupabaseConfig>().url,
      anonKey: sl<SupabaseConfig>().anonKey,
      // NOTIF N-FIX-2: the socket's ONLY error surface is this constructor
      // callback (a final field in core — no setter or start() param the app
      // can reach) — a channelError/timedOut killed the feed silently for
      // the whole process. C-FIX-8 completes the app half of N-AUD-2: after
      // the log, ONE bounded resubscribe with a FRESH member JWT (a
      // retained token may be the expired one that caused the error). One
      // attempt per error event, no retry loops; the whole trigger is
      // guarded — the callback can theoretically fire before the service is
      // constructed, and a failed attempt logs and drops.
      onSubscriptionError: (error) {
        AdawyLog.warning(
          'code=shop.notif.realtime_error err=${error.runtimeType}',
          context: 'shop.notifications',
        );
        unawaited(_resubscribeOnRealtimeError());
      },
    ),
  );
  sl.registerLazySingleton(() => NotificationsCache(sl<AppDatabase>()));
  sl.registerLazySingleton<NotificationsTransport>(
    () => DioNotificationsTransport(
      dio: sl<Dio>(),
      endpoint: sl<ShopEndpoints>().notificationsPath,
      rpcEndpoint: sl<ShopEndpoints>().notificationsMarkReadPath,
      anonKey: sl<SupabaseConfig>().anonKey,
    ),
  );
  sl.registerLazySingleton(
    () => NotificationsRepository(
      transport: sl<NotificationsTransport>(),
      cache: sl<NotificationsCache>(),
      resolveToken: sl<ShopAuthUid>().memberJwt,
      resolveUid: sl<ShopAuthUid>().uid,
    ),
  );
  sl.registerLazySingleton(
    () => NotificationsRealtimeService(
      socket: sl<NotificationsRealtimeSocket>(),
      cache: sl<NotificationsCache>(),
    ),
  );
  // NOTIF N-FIX-1: lazySingleton (was registerFactory) — the factory ×
  // lazy-realtime-service trap died with the factory: a second resolution's
  // close() killed the survivor's realtime feed. ONE app-run instance owns
  // the feed (its documented ownership); app.dart's auth listener re-runs
  // load() on THIS instance as the post-login catch-up.
  sl.registerLazySingleton(
    () => NotificationsCubit(
      repository: sl<NotificationsRepository>(),
      realtime: sl<NotificationsRealtimeService>(),
      resolveUid: sl<ShopAuthUid>().uid,
      resolveToken: sl<ShopAuthUid>().memberJwt,
    ),
  );
  // 2C-2: FCM device registration  the transport rides the SAME shared Dio
  // (PostgREST RPCs from the 2C-1 migration); the service rides the SAME
  // ShopAuthUid tear-offs as every other feature. Lazy in BOTH senses:
  // get_it lazy AND the boot trigger (app.dart) resolves the service only
  // behind a REAL session  signed-out/demo (and every widget test, where
  // the storage read throws) never construct it, so no firebase channel is
  // touched there. The RPC paths live on the transport (FcmRpcPaths) —
  // ShopEndpoints is outside 2C-2's ownership scope.
  sl.registerLazySingleton<FcmTokenTransport>(
    () => DioFcmTokenTransport(
      dio: sl<Dio>(),
      anonKey: sl<SupabaseConfig>().anonKey,
    ),
  );
  sl.registerLazySingleton(
    () => FcmRegistrationService(
      transport: sl<FcmTokenTransport>(),
      hasSupabaseSession: sl<ShopAuthUid>().hasSupabaseSession,
      resolveToken: sl<ShopAuthUid>().memberJwt,
      companyId: sl<CompanyConfig>().companyId,
    ),
  );
  // 2C-3: FCM tray-tap navigation  same lazySingleton posture, same
  // app.dart session gate (the service resolves only behind a REAL
  // session). No external deps: the step-seam defaults ARE the real
  // FirebaseMessaging calls, invoked lazily inside start().
  sl.registerLazySingleton(FcmMessageService.new);
  // Sync UI stack (§8 + §3 triggers). SYNC-LIVE-HARDEN: release builds get
  // the REAL connectivity source (connectivity_plus) so the reconnect
  // trigger actually fires outside debug; debug/tests keep the manual
  // switch (sync_banner.dart's kDebugMode gate reads it). kDebugMode is a
  // compile-time constant  release tree-shakes the manual branch entirely.
  // The `await create()` primes isOnline from checkConnectivity BEFORE any
  // cubit exists, so app-open never misreads priming as a reconnect.
  if (kDebugMode) {
    sl.registerSingleton<SyncConnectivity>(ManualConnectivity());
  } else {
    sl.registerSingleton<SyncConnectivity>(
      await PlusConnectivitySource.create(),
    );
  }
  sl.registerFactory(
    () => SyncCubit(
      push: sl(),
      pull: sl(),
      quotesPull: sl<PullEngine>(instanceName: 'quotesPull'),
      quotesApply: (records) => applyQuoteRecords(
        sl<AppDatabase>(),
        sl<CompanyConfig>(),
        sl<OutboxService>(),
        records,
      ),
      outbox: sl(),
      connectivity: sl(),
      productsApply: (records) =>
          applyProductRecords(sl<AppDatabase>(), sl<CompanyConfig>(), records),
    ),
  );
}

Future<File> _dbFile() async {
  final dir = await getApplicationDocumentsDirectory();
  return File('${dir.path}/shop_sync.db');
}

/// C-FIX-8 (N-AUD-2 app half): the bounded realtime-error recovery  ONE
/// resubscribe attempt per error event, with a FRESH member JWT (the
/// retained `_lastToken` may be the expired one that caused the error).
/// Guarded end to end: a null JWT (signed out / demo-gated / storage
/// failure) drops silently, and any throw (the service resolution included
/// — the callback can theoretically fire before it is constructed) logs and
/// drops. No retry loops; the next error event gets one more attempt.
Future<void> _resubscribeOnRealtimeError() async {
  try {
    final token = await sl<ShopAuthUid>().memberJwt();
    if (token == null) return;
    await sl<NotificationsRealtimeService>().resubscribe(accessToken: token);
  } catch (e) {
    AdawyLog.warning(
      'code=shop.notif.resubscribe_failed err=${e.runtimeType}',
      context: 'shop.notifications',
    );
  }
}

/// AUTH-CYCLE G2→G1 bridge (2026-10-08): the auth interceptor is constructed
/// BEFORE the AuthCubit (which app.dart's BlocProvider creates per app), so
/// the interceptor's `onSessionDead` callback rides this mutable holder —
/// injection registers the hub and hands the interceptor its [fire] tear-off;
/// app.dart points [onSessionDead] at the live cubit at create time. When the
/// refresh grant dies the interceptor clears storage FIRST and then fires —
/// the callback re-runs AuthCubit.restore(), which reads the now-empty store
/// and emits the final signed-out state (`const AuthState()`).
class SessionDeadHub {
  void Function()? _onSessionDead;

  set onSessionDead(void Function()? callback) => _onSessionDead = callback;

  void fire() => _onSessionDead?.call();
}
