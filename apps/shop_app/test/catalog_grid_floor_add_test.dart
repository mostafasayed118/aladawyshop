import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/catalog/presentation/pages/catalog_page.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'package:shop_app/injection.dart';
import 'fakes.dart';
import 'notifications_test_support.dart';

/// FIX-WAVE E-1: the grid card's + landed qty 1 via add() — below every
/// item's B2B floor, so the line always blocked the quote submit. The card
/// floors at [Product.minQty] (the scan-session precedent, scan _onCode).
void main() {
  late AppDatabase db;
  late CompanyConfig supplies;
  final str = AppStrings('ar');

  setUp(() async {
    await sl.reset();
    db = AppDatabase(NativeDatabase.memory());
    supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    sl.registerSingleton<AppDatabase>(db);
    sl.registerSingleton<ProductRepository>(
      ProductRepository(db: db, company: supplies),
    );
    sl.registerSingleton(ManualConnectivity());
  });

  tearDown(() async {
    await sl.reset();
    await db.close();
  });

  SyncCubit makeSync() {
    final outbox = OutboxService(db: db, company: supplies);
    return SyncCubit(
      push: SyncEngine(outbox: outbox, transport: FakePushTransport()),
      pull: PullEngine(outbox: outbox, transport: FakePullTransport()),
      quotesPull: PullEngine(outbox: outbox, transport: FakePullTransport()),
      quotesApply: (_) async {},
      outbox: outbox,
      connectivity: sl<ManualConnectivity>(),
      productsApply: (_) async {},
    );
  }

  Widget harness(CatalogCubit cubit, CartCubit cart, SyncCubit sync) =>
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: cart),
            BlocProvider.value(value: cubit),
            BlocProvider.value(value: sync),
            BlocProvider.value(value: silentCubitWithOwnDb()),
          ],
          child: const ShopCatalogPage(),
        ),
      );

  testWidgets('grid card + adds the line at minQty, not 1', (t) async {
    final cubit = CatalogCubit(repo: sl<ProductRepository>())..load();
    final cart = CartCubit();
    final sync = makeSync();
    await t.pumpWidget(harness(cubit, cart, sync));
    await t.pumpAndSettle();

    final first = cubit.state.visible.first;
    // The identity cell is tall — the first row's + sits below the fold at
    // the default surface (it IS built; only offscreen).
    await t.ensureVisible(find.byTooltip(str.addToQuote).first);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip(str.addToQuote).first);
    await t.pumpAndSettle();

    expect(cart.state.lines, hasLength(1));
    expect(cart.state.lines.single.product.code, first.code);
    // The floor, not a bare unit — this is what keeps the line submittable.
    expect(cart.state.lines.single.qty, first.minQty);
    expect(cart.state.lines.single.qty, isNot(1));

    // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 200));
  });
}
