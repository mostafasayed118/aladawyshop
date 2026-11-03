import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/catalog/presentation/pages/home_page.dart';
import 'package:shop_app/features/version/data/min_version_transport.dart';
import 'package:shop_app/features/version/presentation/version_banner.dart';
import 'package:shop_app/features/version/presentation/version_required_sheet.dart';
import 'package:shop_app/features/version/store_launcher.dart';
import 'package:shop_app/features/version/version_gate.dart';

/// TIPS-4 UI gate: the soft banner + hard sheet + the home wiring, pumped
/// DIRECTLY over minimal harnesses (NO production router/shell  the home
/// harness rides a ONE-route test GoRouter, because AdawyAppBar's
/// `context.canPop()` needs A router, not THE production one). Small ~20ms
/// pump steps only (the modal route animates  no pumpAndSettle); every
/// seam is faked  no platform channels, no live network. The l10n strings
/// assert through the REAL AppStrings getters.

class FakeMinVersionTransport implements MinVersionTransport {
  ({String minVersion, bool hard})? row;
  int calls = 0;

  @override
  Future<({String minVersion, bool hard})?> fetchShopMinVersion() async {
    calls++;
    return row;
  }
}

class FakeUpdateLauncher implements UpdateLauncher {
  int calls = 0;

  @override
  void openStorePage() => calls++;
}

const _delegates = [
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

Widget bannerHarness(VersionGate gate) => MaterialApp(
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar'), Locale('en')],
  localizationsDelegates: _delegates,
  home: Scaffold(
    body: Column(children: [VersionBanner(gate: gate)]),
  ),
);

/// Modal-entry host  a bare MaterialApp + one button that opens the sheet
/// (the rating_prompt_card dialog-host shape).
Widget sheetHost(VersionGate gate) => MaterialApp(
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar'), Locale('en')],
  localizationsDelegates: _delegates,
  home: Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: FilledButton(
          onPressed: () => VersionRequiredSheet.show(context, gate: gate),
          child: const Text('GO'),
        ),
      ),
    ),
  ),
);

/// Direct sheet-content host (content asserts without the route).
Widget sheetBodyHarness(VersionGate gate) => MaterialApp(
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar'), Locale('en')],
  localizationsDelegates: _delegates,
  home: Scaffold(body: VersionRequiredSheet(gate: gate)),
);

/// The home harness: ShopHomePage with the gate INJECTED (constructor seam)
/// over a minimal CatalogCubit on an unseeded in-memory db (home renders
/// fine with an empty shelf  the assertions target the banner/sheet). The
/// one-route test GoRouter exists because AdawyAppBar reads context.canPop
/// (go_router 18 throws without A router); it is NOT the production shell.
Widget homeHarness(VersionGate gate, AppDatabase db, CompanyConfig company) {
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/home',
        builder: (_, _) => BlocProvider(
          create: (_) => CatalogCubit(
            repo: ProductRepository(db: db, company: company),
          ),
          child: ShopHomePage(versionGate: gate),
        ),
      ),
    ],
  );
  return MaterialApp.router(
    routerConfig: router,
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: _delegates,
  );
}

void main() {
  final str = const AppStrings('ar');

  Future<void> pumpSteps(WidgetTester t, {int steps = 4}) async {
    for (var i = 0; i < steps; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
  }

  group('VersionBanner (soft surface)', () {
    testWidgets('soft verdict -> banner text + [حدّث الآن] + [لاحقًا]', (
      tester,
    ) async {
      final gate = VersionGate(
        transport: FakeMinVersionTransport()
          ..row = (minVersion: '1.1.0', hard: false),
        launcher: FakeUpdateLauncher(),
        isAndroid: true,
      );
      await gate.load(); // the fake resolves immediately
      await tester.pumpWidget(bannerHarness(gate));
      await pumpSteps(tester);
      expect(find.text(str.updateAvailableBanner), findsOneWidget);
      expect(find.text(str.updateNow), findsOneWidget);
      expect(find.text(str.updateLater), findsOneWidget);
    });

    testWidgets('idle/hard verdict -> the banner hides (the sheet owns hard)', (
      tester,
    ) async {
      final launcher = FakeUpdateLauncher();
      final idle = VersionGate(
        transport: FakeMinVersionTransport(),
        launcher: launcher,
        isAndroid: true,
      );
      await idle.load(); // null row -> idle
      await tester.pumpWidget(bannerHarness(idle));
      await pumpSteps(tester);
      expect(find.text(str.updateAvailableBanner), findsNothing);

      final hard = VersionGate(
        transport: FakeMinVersionTransport()
          ..row = (minVersion: '1.1.0', hard: true),
        launcher: launcher,
        isAndroid: true,
      );
      await hard.load();
      await tester.pumpWidget(bannerHarness(hard));
      await pumpSteps(tester);
      expect(find.text(str.updateAvailableBanner), findsNothing);
    });

    testWidgets('[حدّث الآن] fires the launcher; the banner stays', (
      tester,
    ) async {
      final launcher = FakeUpdateLauncher();
      final gate = VersionGate(
        transport: FakeMinVersionTransport()
          ..row = (minVersion: '1.1.0', hard: false),
        launcher: launcher,
        isAndroid: true,
      );
      await gate.load();
      await tester.pumpWidget(bannerHarness(gate));
      await pumpSteps(tester);
      await tester.tap(find.text(str.updateNow));
      await pumpSteps(tester);
      expect(launcher.calls, 1);
      expect(find.text(str.updateAvailableBanner), findsOneWidget);
    });

    testWidgets('[لاحقًا] dismisses for this session (banner gone)', (
      tester,
    ) async {
      final launcher = FakeUpdateLauncher();
      final gate = VersionGate(
        transport: FakeMinVersionTransport()
          ..row = (minVersion: '1.1.0', hard: false),
        launcher: launcher,
        isAndroid: true,
      );
      await gate.load();
      await tester.pumpWidget(bannerHarness(gate));
      await pumpSteps(tester);
      await tester.tap(find.text(str.updateLater));
      await pumpSteps(tester);
      expect(find.text(str.updateAvailableBanner), findsNothing);
      expect(launcher.calls, 0);
    });
  });

  group('VersionRequiredSheet (hard surface)', () {
    testWidgets('renders title + body + [حدّث الآن]; tap fires the launcher', (
      tester,
    ) async {
      final launcher = FakeUpdateLauncher();
      final gate = VersionGate(
        transport: FakeMinVersionTransport(),
        launcher: launcher,
        isAndroid: true,
      );
      await tester.pumpWidget(sheetBodyHarness(gate));
      await pumpSteps(tester);
      expect(find.text(str.updateRequiredTitle), findsOneWidget);
      expect(find.text(str.updateRequiredBody), findsOneWidget);
      expect(find.text(str.updateNow), findsOneWidget);
      await tester.tap(find.text(str.updateNow));
      await pumpSteps(tester);
      expect(launcher.calls, 1);
    });

    testWidgets('the modal route: barrier tap does NOT dismiss (hard gate)', (
      tester,
    ) async {
      final gate = VersionGate(
        transport: FakeMinVersionTransport(),
        launcher: FakeUpdateLauncher(),
        isAndroid: true,
      );
      await tester.pumpWidget(sheetHost(gate));
      await tester.tap(find.text('GO'));
      await pumpSteps(tester, steps: 5);
      expect(find.text(str.updateRequiredTitle), findsOneWidget);
      // A tap on the barrier (top-left, far from the bottom sheet) closes
      // ordinary sheets  NOT this one (isDismissible: false).
      await tester.tapAt(const Offset(20, 60));
      await pumpSteps(tester, steps: 3);
      expect(find.text(str.updateRequiredTitle), findsOneWidget);
    });
  });

  group('home wiring (ShopHomePage + injected gate)', () {
    late AppDatabase db;
    late CompanyConfig supplies;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      supplies = CompanyConfig('supplies');
    });

    tearDown(() async {
      await db.close();
    });

    testWidgets('soft verdict -> the banner rides the TOP of home content', (
      tester,
    ) async {
      final launcher = FakeUpdateLauncher();
      final gate = VersionGate(
        transport: FakeMinVersionTransport()
          ..row = (minVersion: '1.1.0', hard: false),
        launcher: launcher,
        isAndroid: true,
      );
      await tester.pumpWidget(homeHarness(gate, db, supplies));
      await pumpSteps(tester, steps: 5);
      expect(find.text(str.updateAvailableBanner), findsOneWidget);
      // The single-shot load: the home entry fires it exactly once.
      expect(gate.state.value, VersionGateState.soft);
    });

    testWidgets('hard verdict -> the non-dismissible sheet mounts over home', (
      tester,
    ) async {
      final launcher = FakeUpdateLauncher();
      final gate = VersionGate(
        transport: FakeMinVersionTransport()
          ..row = (minVersion: '1.1.0', hard: true),
        launcher: launcher,
        isAndroid: true,
      );
      await tester.pumpWidget(homeHarness(gate, db, supplies));
      await pumpSteps(tester, steps: 6);
      expect(find.text(str.updateRequiredTitle), findsOneWidget);
      expect(find.text(str.updateAvailableBanner), findsNothing);
      // [حدّث الآن] hands off to the launcher; the sheet STAYS (PopScope).
      await tester.tap(find.text(str.updateNow));
      await pumpSteps(tester, steps: 2);
      expect(launcher.calls, 1);
      expect(find.text(str.updateRequiredTitle), findsOneWidget);
    });

    testWidgets('fetch failure -> NOTHING on home (fail-open, never bricks)', (
      tester,
    ) async {
      final gate = VersionGate(
        transport: FakeMinVersionTransport(), // row stays null
        launcher: FakeUpdateLauncher(),
        isAndroid: true,
      );
      await tester.pumpWidget(homeHarness(gate, db, supplies));
      await pumpSteps(tester, steps: 5);
      expect(find.text(str.updateAvailableBanner), findsNothing);
      expect(find.text(str.updateRequiredTitle), findsNothing);
      expect(gate.state.value, VersionGateState.idle);
    });
  });
}
