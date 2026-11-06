import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/app_strings.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/catalog/presentation/pages/home_page.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/version/data/min_version_transport.dart';
import 'package:shop_app/features/version/store_launcher.dart';
import 'package:shop_app/features/version/version_gate.dart';
import 'package:shop_app/injection.dart';

import 'notifications_test_support.dart';

/// RESPONSIVE (2026-11-06) gate for the shop home hero: below desktop the
/// historical full-bleed watermark stays; at/above 1024 the hero becomes an
/// editorial two-pane (copy capped at a 640 reading measure | brand mark as
/// a real pane) with the watermark gone.
void main() {
  late AppDatabase db;
  final str = AppStrings('ar');

  setUp(() async {
    await sl.reset();
    db = AppDatabase(NativeDatabase.memory());
    final supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    sl.registerSingleton<SyncSchemaDb>(db);
    sl.registerSingleton<AppDatabase>(db);
    sl.registerSingleton<CompanyConfig>(supplies);
    sl.registerLazySingleton<ProductRepository>(
      () => ProductRepository(db: sl(), company: sl()),
    );
  });

  tearDown(() async {
    await sl.reset();
    await db.close();
  });

  Widget shell(Widget child) => MaterialApp.router(
    routerConfig: GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (_, _) => MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) => CartCubit(products: sl<ProductRepository>()),
              ),
              BlocProvider(
                create: (_) =>
                    CatalogCubit(repo: sl<ProductRepository>())..load(),
              ),
              BlocProvider.value(value: silentCubit(db)),
            ],
            child: child,
          ),
        ),
      ],
    ),
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    themeMode: ThemeMode.dark,
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
  );

  Future<void> pumpAt(WidgetTester t, Size size) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      shell(
        ShopHomePage(
          versionGate: VersionGate(
            transport: _NoopVersionTransport(),
            launcher: _NoopUpdateLauncher(),
            isAndroid: true,
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
  }

  Finder watermark() =>
      find.byWidgetPredicate((w) => w is Opacity && w.opacity == 0.14);

  Finder copyMeasure() => find.byWidgetPredicate(
    (w) => w is ConstrainedBox && w.constraints.maxWidth == 640,
  );

  testWidgets('desktop 1440: two-pane hero  no watermark, capped copy', (
    t,
  ) async {
    await pumpAt(t, const Size(1440, 900));
    expect(t.takeException(), isNull);
    // Wide: the mark is a real pane, the bleeding watermark is gone and the
    // copy keeps the 640 measure.
    expect(watermark(), findsNothing);
    expect(copyMeasure(), findsOneWidget);
    // The hero copy is still there (one source, both layouts).
    expect(find.text(str.homeHeadline), findsOneWidget);
  });

  testWidgets('tablet 810: historical single-column hero keeps its watermark', (
    t,
  ) async {
    await pumpAt(t, const Size(810, 1080));
    expect(t.takeException(), isNull);
    expect(watermark(), findsOneWidget);
    expect(copyMeasure(), findsNothing);
  });

  testWidgets('mobile 390: historical single-column hero keeps its watermark', (
    t,
  ) async {
    await pumpAt(t, const Size(390, 844));
    expect(t.takeException(), isNull);
    expect(watermark(), findsOneWidget);
    expect(copyMeasure(), findsNothing);
  });
}

/// No version row  the gate stays idle (fail-open), the banner collapses.
class _NoopVersionTransport implements MinVersionTransport {
  @override
  Future<({String minVersion, bool hard})?> fetchShopMinVersion() async => null;
}

class _NoopUpdateLauncher implements UpdateLauncher {
  @override
  void openStorePage() {}
}
