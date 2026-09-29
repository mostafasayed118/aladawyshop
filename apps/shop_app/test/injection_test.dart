import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/config.dart';
import 'package:shop_app/db/app_database.dart';
import 'package:shop_app/db/repositories.dart';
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
    expect(sl<PullTransport>(), isA<DioPullTransport>());
    expect(sl<SyncEngine>(), isNotNull);
    expect(sl<PullEngine>(), isNotNull);
    expect(sl<AuthCubit>(), isNotNull);
    expect(sl<ProductRepository>(), isNotNull);
    expect(sl<QuoteRepository>(), isNotNull);
    expect(sl<QuoteItemRepository>(), isNotNull);
    expect(sl<ShopEndpoints>().pushPath, isNotEmpty);

    await sl.reset();
  });
}
