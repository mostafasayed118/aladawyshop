import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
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

/// FIX-WAVE C-2: home identity smoke  hero, marquee, stats band, category
/// grid, bestseller rail and the closing CTA all render, and the whole
/// scroll pass stays overflow-clean (flutter_test promotes RenderFlex
/// overflow to a thrown error  a clean pass IS the gate).
///
/// CLOCKS: the hero marquee's driver `repeat()`s FOREVER (home_widgets
/// TEST-ZONE)  pumpAndSettle is BANNED here. Bounded 20ms pumps only.
class _FakeMinVersionTransport implements MinVersionTransport {
  @override
  Future<({String minVersion, bool hard})?> fetchShopMinVersion() async =>
      null;
}

class _FakeUpdateLauncher implements UpdateLauncher {
  @override
  void openStorePage() {}
}

void main() {
  late AppDatabase db;
  late VersionGate gate;
  final str = AppStrings('ar');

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

  Finder typed(String typeName) => find.byWidgetPredicate(
    (w) => w.runtimeType.toString() == typeName,
    skipOffstage: false,
  );

  testWidgets('home bands render + scroll clean (no overflow)', (t) async {
    await t.pumpWidget(harness());
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }

    // Hero band (first viewport): eyebrow + headline + the CTA pair.
    expect(find.text(str.homeEyebrow), findsOneWidget);
    expect(find.text(str.homeHeadline), findsOneWidget);
    expect(find.text(str.homeBrowseCta), findsOneWidget);
    expect(find.text(str.homePricingCta), findsOneWidget);
    // The marquee rides the hero's bottom edge (image-only tiles).
    expect(typed('_HeroMarquee'), findsOneWidget);

    // Scroll pass: walk the page until every lower band has rendered.
    // Lazy ListView children only materialize within viewport+cacheExtent
    //  a drag LOOP until found (house lesson), never pumpAndSettle.
    final markers = <String, Finder>{
      'stats': find.text(str.homeStatSameDay),
      'categories': typed('_CategoryCell'),
      'rail': typed('_RailCell'),
      'cta': find.text(str.homeCtaButton),
    };
    final seen = <String>{};
    for (var i = 0; i < 40; i++) {
      markers.forEach((name, finder) {
        if (finder.evaluate().isNotEmpty) seen.add(name);
      });
      if (seen.length == markers.length) break;
      await t.drag(find.byType(ListView).first, const Offset(0, -450));
      await t.pump(const Duration(milliseconds: 20));
      await t.pump(const Duration(milliseconds: 20));
    }
    markers.forEach((name, finder) {
      expect(seen, contains(name), reason: 'band "$name" never rendered');
    });

    // No overflow exception surfaced across the whole pass.
    expect(t.takeException(), isNull);

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 20));
  });
}
