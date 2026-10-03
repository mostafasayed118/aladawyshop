import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/shared/config/shop_endpoints.dart';
import 'package:shop_app/shared/config/shop_supabase_config.dart';
import 'package:shop_app/shared/auth/shop_auth_uid.dart';
import 'package:shop_app/features/quote/services/quote_lifecycle_service.dart';
import 'package:shop_app/features/quote/services/quote_lifecycle_transport.dart';
import 'package:shop_app/features/sync/services/quotes_pull_transport.dart';
import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/injection.dart';

/// Stock `flutter test` compiles WITHOUT defines — exactly the fail-closed
/// composition a bare build sees: config must be injected explicitly here,
/// and resolve() must throw (no demo fallback).
const testSupabase = SupabaseConfig(
  url: 'https://test-project.supabase.co',
  anonKey: 'anon-test-key-not-a-real-credential-0123456789abcdef',
);

void main() {
  test('composition root wires tenant + auth + sync (in-memory db)', () async {
    await initDI(
      dbOverride: AppDatabase(NativeDatabase.memory()),
      supabaseOverride: testSupabase,
    );

    expect(sl<CompanyConfig>().companyId, 'supplies');

    final auth = sl<AuthConfig>();
    // PROD-COMPOSITION: demo autofill is define-injected and EMPTY by
    // default — a stock build autofills nothing (fail-closed).
    expect(auth.demoEmail, isEmpty);
    expect(auth.demoPassword, isEmpty);
    expect(auth.demoOtp, isEmpty);

    expect(sl<Dio>(), isNotNull);
    expect(sl<AppDatabase>(), isNotNull);
    expect(sl<SyncSchemaDb>(), isNotNull);
    expect(sl<OutboxService>().companyId, 'supplies');
    expect(sl<SyncTransport>(), isA<DioSyncTransport>());
    // Pull goes through the Postgres RPC (POST /rest/v1/rpc/<fn>), not the
    // legacy GET transport: the function pages on the composite cursor.
    expect(sl<PullTransport>(), isA<DioRpcPullTransport>());
    expect(sl<SyncEngine>(), isNotNull);
    expect(sl<PullEngine>(), isNotNull);
    // Second pull pair (QUOTES-PULL): quotes straight from PostgREST,
    // registered BESIDE the products pair (named instances).
    expect(
      sl<PullTransport>(instanceName: 'quotesPull'),
      isA<DioQuotesPullTransport>(),
    );
    expect(sl<PullEngine>(instanceName: 'quotesPull'), isNotNull);
    expect(sl<ShopEndpoints>().quotesPath, '/rest/v1/quotes');
    expect(sl<ShopAuthUid>(), isNotNull);
    expect(sl<AuthCubit>(), isNotNull);
    expect(sl<ProductRepository>(), isNotNull);
    expect(sl<QuoteRepository>(), isNotNull);
    expect(sl<QuoteItemRepository>(), isNotNull);
    // QUOTES-LIFECYCLE: transport (direct PostgREST GET) + service wired.
    expect(sl<QuoteLifecycleTransport>(), isA<DioQuoteLifecycleTransport>());
    expect(sl<QuoteLifecycleService>(), isNotNull);

    // Endpoints base URL comes FROM the resolved config (no placeholder
    // host), and the pull path is the RPC whose name matches the migration.
    final endpoints = sl<ShopEndpoints>();
    expect(endpoints.baseUrl, testSupabase.url);
    expect(endpoints.pullPath, '/rest/v1/rpc/get_products_for_company');

    // The injected anon key is present and is NOT a service_role/secret key.
    final supa = sl<SupabaseConfig>();
    expect(supa.isConfigured, isTrue);
    expect(supa.anonKey.toLowerCase(), isNot(contains('service_role')));

    // SupabaseAuthClient refuses a service_role key outright (see ctor).
    expect(sl<SupabaseAuthClient>(), isNotNull);

    // dbOverride path never seeds: tests own their fixtures explicitly.
    // (The real-device path seeds in initDI — that is why the catalog was
    // empty on device before this regression test existed.)
    expect(await sl<ProductRepository>().count(), 0);

    await sl.reset();
  });

  test('ShopSupabaseConfig.resolve fails closed without defines', () {
    // No defines under stock `flutter test` → resolve MUST throw instead of
    // handing back demo values.
    expect(() => ShopSupabaseConfig.resolve(), throwsStateError);
  });
}
