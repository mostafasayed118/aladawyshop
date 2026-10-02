import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/shared/config/shop_endpoints.dart';
import 'package:shop_app/shared/auth/shop_auth_uid.dart';
import 'package:shop_app/features/quote/services/quote_lifecycle_service.dart';
import 'package:shop_app/features/quote/services/quote_lifecycle_transport.dart';
import 'package:shop_app/features/sync/services/quotes_pull_transport.dart';
import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/injection.dart';

void main() {
  test('composition root wires tenant + auth + sync (in-memory db)', () async {
    await initDI(dbOverride: AppDatabase(NativeDatabase.memory()));

    expect(sl<CompanyConfig>().companyId, 'supplies');

    final auth = sl<AuthConfig>();
    expect(auth.demoEmail, 'demo@adawygroup.com');
    expect(auth.demoOtp, '123456');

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

    // Endpoints point at the live Supabase project, and the pull path is the
    // RPC whose name matches the migration file.
    final endpoints = sl<ShopEndpoints>();
    expect(endpoints.baseUrl, SupabaseConfig.fromEnvironment.url);
    expect(endpoints.pullPath, '/rest/v1/rpc/get_products_for_company');

    // The anon key is present and is NOT a service_role/secret key.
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
}
