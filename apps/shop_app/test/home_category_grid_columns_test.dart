import 'package:adawy_core/adawy_core.dart';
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
import 'package:shop_app/features/version/data/min_version_transport.dart';
import 'package:shop_app/features/version/store_launcher.dart';
import 'package:shop_app/features/version/version_gate.dart';

/// FIX-WAVE B-3: the home category grid decided its columns from the WINDOW
/// width (mq.size.width); the responsive standard makes grids LOCAL
/// decisions  LayoutBuilder on the grid's own constraints (about_page
/// _textColumns precedent, home_page _categoryGrid). The regression pins
/// the column count at the standard band centers (375 phone / 810 tablet /
/// 1440 desktop), where the local decision matches the old window math.
///
/// Reading the count: 6 seeded categories  the cells of one rendered row
/// share their top Y, so the first row's width group == the column count
/// (6 divides evenly by 1, 2 and 3  no short trailing row).
///
/// CLOCKS: the hero marquee ticker repeats forever  bounded 20ms pumps
/// only, NEVER pumpAndSettle.
class _FakeMinVersionTransport implements MinVersionTransport {
  @override
  Future<({String minVersion, bool hard})?> fetchShopMinVersion() async =>
      null;
}

class _FakeUpdateLauncher implements UpdateLauncher {
  @override
  void openStorePage() {}
}

Finder _gridCell() => find.byWidgetPredicate(
  (w) => w.runtimeType.toString() == '_CategoryCell',
  skipOffstage: false,
);

void main() {
  late AppDatabase db;
  late VersionGate gate;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await seedSupplies(db, CompanyConfig('supplies'));
    gate = VersionGate(
      transport: _FakeMinVersionTransport(),
      launcher: _FakeUpdateLauncher(),
      isAndroid: false,
    );
  });

  tearDown(() async {
    gate.dispose();
    await db.close();
  });

  Widget harness() => MaterialApp.router(
    routerConfig: GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (_, _) => BlocProvider(
            create: (_) => CatalogCubit(
              repo: ProductRepository(
                db: db,
                company: CompanyConfig('supplies'),
              ),
            ),
            child: ShopHomePage(versionGate: gate),
          ),
        ),
      ],
    ),
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
  );

  /// Scroll the page ListView (bounded 20ms pumps) until the category grid
  /// materializes  the hero fills the first viewport, lazy children below.
  Future<void> scrollToGrid(WidgetTester t) async {
    for (var i = 0; i < 30; i++) {
      if (_gridCell().evaluate().isNotEmpty) return;
      await t.drag(find.byType(ListView).first, const Offset(0, -400));
      await t.pump(const Duration(milliseconds: 20));
      await t.pump(const Duration(milliseconds: 20));
    }
    fail('the category grid never became visible');
  }

  /// Column count of the first rendered grid row  cells sharing the
  /// smallest top Y (0.5 px tolerance for sub-pixel layout).
  int firstRowColumns(WidgetTester t) {
    final cells = _gridCell().evaluate().toList();
    expect(cells, isNotEmpty);
    double topOf(Element e) =>
        (e.renderObject! as RenderBox).localToGlobal(Offset.zero).dy;
    final minTop = cells.map(topOf).reduce(
      (a, b) => a < b ? a : b,
    );
    return cells.where((e) => (topOf(e) - minTop).abs() < 0.5).length;
  }

  Future<void> pumpAt(WidgetTester t, Size size) async {
    await t.binding.setSurfaceSize(size);
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(harness());
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
    await scrollToGrid(t);
  }

  testWidgets('phone 375: one column', (t) async {
    await pumpAt(t, const Size(375, 844));
    expect(firstRowColumns(t), 1);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('tablet 810: two columns', (t) async {
    await pumpAt(t, const Size(810, 1080));
    expect(firstRowColumns(t), 2);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('desktop 1440: three columns', (t) async {
    await pumpAt(t, const Size(1440, 1200));
    expect(firstRowColumns(t), 3);
    await t.pumpWidget(const SizedBox());
  });
}
