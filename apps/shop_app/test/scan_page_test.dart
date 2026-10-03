import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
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
import 'package:shop_app/features/catalog/presentation/pages/scan_page.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/injection.dart';

/// CATALOG-UX round 4: the scan SESSION — decoded codes resolve against the
/// shelf and land in the cart directly; the page never pops with a string.
/// The real MobileScanner view is never built (injected seam), so no
/// platform channel is touched.
void main() {
  late AppDatabase db;
  final str = AppStrings('ar');

  // The shell harness: CatalogCubit + CartCubit above the scan route, plus a
  // /home/quote target the bottom bar can push (asserted via a marker page).
  Widget harness({
    Widget Function(void Function(String))? scanner,
    CoachMarkStore? coachMarkStore,
  }) =>
      MaterialApp.router(
        routerConfig: GoRouter(
          initialLocation: '/scan',
          routes: [
            GoRoute(
              path: '/scan',
              builder: (_, _) => MultiBlocProvider(
                providers: [
                  BlocProvider(
                    create: (_) =>
                        CatalogCubit(repo: sl<ProductRepository>())..load(),
                  ),
                  BlocProvider(
                    create: (_) => CartCubit(products: sl<ProductRepository>()),
                  ),
                ],
                child: ScanPage(
                  scannerBuilder: (onCode) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FilledButton(
                        onPressed: () => onCode('229'),
                        child: const Text('FAKE-DECODE-KNOWN'),
                      ),
                      FilledButton(
                        onPressed: () => onCode('59'),
                        child: const Text('FAKE-DECODE-SECOND'),
                      ),
                      FilledButton(
                        onPressed: () => onCode('99999'),
                        child: const Text('FAKE-DECODE-UNKNOWN'),
                      ),
                    ],
                  ),
                  coachMarkStore: coachMarkStore,
                ),
              ),
            ),
            GoRoute(
              path: '/home/quote',
              builder: (_, _) => const Scaffold(body: Text('QUOTE-TARGET')),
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

  setUp(() async {
    await sl.reset();
    db = AppDatabase(NativeDatabase.memory());
    final supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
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
  testWidgets('a known code lands in the cart at the item floor + strip',
      (t) async {
    await t.pumpWidget(harness());
    await t.pumpAndSettle();

    // 229 (بكرة لاصق كريستال ١٥٠ متر) has minQty 24 — one decode adds that.
    await t.tap(find.text('FAKE-DECODE-KNOWN'));
    await t.pumpAndSettle();
    expect(find.text(str.scanAdded('بكرة لاصق كريستال ١٥٠ متر', 24)), findsOneWidget);
    expect(find.text('QUOTE-TARGET'), findsNothing); // still scanning

    // CATALOG-UX round 5: the quote CTA carries the distinct-item count.
    expect(find.text(str.scanOpenQuoteN(1)), findsOneWidget);

    // The camera stays live — a second (different) item accumulates.
    await t.tap(find.text('FAKE-DECODE-SECOND'));
    await t.pumpAndSettle();
    expect(find.text(str.scanOpenQuoteN(2)), findsOneWidget);

    final cart = BlocProvider.of<CartCubit>(
      t.element(find.byType(ScanPage)),
    );
    expect(cart.state.lines, hasLength(2));
    expect(cart.state.lines[0].product.code, '229');
    expect(cart.state.lines[0].qty, 24);
    expect(cart.state.lines[1].qty, 20); // '59' floor
  });

  testWidgets('an unknown code shows the red strip, cart untouched', (t) async {
    await t.pumpWidget(harness());
    await t.pumpAndSettle();

    await t.tap(find.text('FAKE-DECODE-UNKNOWN'));
    await t.pumpAndSettle();
    expect(find.text(str.scanUnknown), findsOneWidget);

    final cart = BlocProvider.of<CartCubit>(
      t.element(find.byType(ScanPage)),
    );
    expect(cart.state.lines, isEmpty);
  });

  testWidgets('CATALOG-UX round 7: manual entry feeds the same _onCode path',
      (t) async {
    await t.pumpWidget(harness());
    await t.pumpAndSettle();

    // The keyboard icon is NOT gated on the camera controller — it shows
    // even in the plugin-less harness.
    await t.tap(find.byTooltip(str.scanManual));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '229');
    await t.tap(find.text(str.scanManualAdd));
    await t.pumpAndSettle();

    // Same floor + strip as a clean scan.
    expect(
      find.text(str.scanAdded('بكرة لاصق كريستال ١٥٠ متر', 24)),
      findsOneWidget,
    );
    final cart = BlocProvider.of<CartCubit>(
      t.element(find.byType(ScanPage)),
    );
    expect(cart.state.lines.single.qty, 24);

    // Empty submit = silent no-op (dialog reopens not; strip untouched).
    await t.tap(find.byTooltip(str.scanManual));
    await t.pumpAndSettle();
    await t.tap(find.text(str.scanManualAdd));
    await t.pumpAndSettle();
    expect(cart.state.lines, hasLength(1));
  });

  testWidgets('the bottom bar pushes to the quote', (t) async {
    await t.pumpWidget(harness());
    await t.pumpAndSettle();

    await t.tap(find.text(str.scanOpenQuote));
    await t.pumpAndSettle();
    expect(find.text('QUOTE-TARGET'), findsOneWidget);
  });

  testWidgets('coach mark shows once, dismiss-forever persists', (t) async {
    final store = _FakeCoachMarkStore();
    await t.pumpWidget(harness(coachMarkStore: store));
    await t.pumpAndSettle();
    expect(find.text(str.coachScan), findsOneWidget);

    // "Don't show again" hides the bubble AND persists through the store.
    await t.tap(find.text(str.coachDontShowAgain));
    await t.pumpAndSettle();
    expect(find.text(str.coachScan), findsNothing);
    expect(store.dismissedIds, contains('shop.scan'));
  });

  testWidgets('scan title is localized EN', (t) async {
    await t.pumpWidget(
      MaterialApp.router(
        routerConfig: GoRouter(
          initialLocation: '/scan',
          routes: [
            GoRoute(
              path: '/scan',
              // The quote CTA's count badge reads CartCubit at build time.
              builder: (_, _) => MultiBlocProvider(
                providers: [
                  BlocProvider(
                    create: (_) =>
                        CatalogCubit(repo: sl<ProductRepository>())..load(),
                  ),
                  BlocProvider(
                    create: (_) => CartCubit(products: sl<ProductRepository>()),
                  ),
                ],
                child: ScanPage(
                  scannerBuilder: (onCode) => const SizedBox.shrink(),
                ),
              ),
            ),
          ],
        ),
        locale: const Locale('en'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
      ),
    );
    await t.pumpAndSettle();
    expect(find.text(AppStrings('en').scanTitle), findsOneWidget);
  });
}

/// In-memory coach-mark store (never dismissed by default).
class _FakeCoachMarkStore implements CoachMarkStore {
  final dismissedIds = <String>{};

  @override
  Future<bool> isDismissed(String markId) async => dismissedIds.contains(markId);

  @override
  Future<void> dismiss(String markId) async => dismissedIds.add(markId);
}
