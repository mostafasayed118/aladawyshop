import 'package:adawy_l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pack_app/app.dart';
import 'package:pack_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:pack_app/features/catalog/presentation/widgets/product_card.dart';
import 'package:pack_app/shared/data/mock_data.dart';
import 'package:pack_app/shared/domain/pack_models.dart';
import 'package:pack_app/shared/routing/router.dart';

void main() {
  group('CatalogCubit', () {
    late CatalogCubit cubit;
    setUp(() => cubit = CatalogCubit());

    test('initial: all 15', () {
      expect(cubit.state.results.length, 15);
      expect(cubit.state.category, isNull);
      expect(cubit.state.isFiltered, isFalse);
    });

    test('category filters: 1 roll / 7 bags / 7 specialty', () {
      cubit.filterBy(null);
      expect(cubit.state.results.length, 15);
      cubit.filterBy(ProductCategory.rolls);
      expect(cubit.state.results.length, 1);
      expect(cubit.state.results.single.slug, 'flexible-rolls');
      cubit.filterBy(ProductCategory.bags);
      expect(cubit.state.results.length, 7);
      cubit.filterBy(ProductCategory.specialty);
      expect(cubit.state.results.length, 7);
    });

    test('search "zipper" (EN) -> 4 formats (incl. slider)', () {
      cubit.search('zipper');
      expect(cubit.state.results.map((p) => p.slug).toSet(), {
        'stand-up-pouch-with-zipper',
        'box-bag-with-pocket-zipper',
        'three-side-bag-with-zipper',
        'slider-zipper-lock-bag',
      });
      expect(cubit.state.isFiltered, isTrue);
    });

    test('search "سحّاب" (AR) -> 4 formats', () {
      cubit.search('سحّاب');
      expect(cubit.state.results.length, 4);
    });

    test('combined filter + search: specialty + zipper -> 4', () {
      cubit.filterBy(ProductCategory.specialty);
      cubit.search('zipper');
      expect(cubit.state.results.length, 4);
      expect(
        cubit.state.results.every(
          (p) => p.category == ProductCategory.specialty,
        ),
        isTrue,
      );
    });

    test('reset clears everything', () {
      cubit.filterBy(ProductCategory.bags);
      cubit.search('zipper');
      cubit.reset();
      expect(cubit.state.results.length, 15);
      expect(cubit.state.isFiltered, isFalse);
    });
  });

  group('catalog page (widget)', () {
    // Tall standard-width viewport (390x2100 logical) so the whole lazy grid
    // builds and chip taps land where expected.
    void useTallView(WidgetTester tester) {
      tester.view.physicalSize = const Size(1170, 6300);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
    }

    Future<void> pumpCatalog(WidgetTester tester) async {
      useTallView(tester);
      await tester.pumpWidget(const PackApp());
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byIcon(Icons.inventory_2_outlined).last);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('chips filter the grid', (tester) async {
      await pumpCatalog(tester);

      expect(
        find.byType(ProductCard, skipOffstage: false).evaluate().length,
        lessThanOrEqualTo(15),
      ); // lazy grid: 15 built at most

      // NB: the rolls category label equals the first product's name —
      // match the chip widget itself, not the bare text.
      await tester.tap(
        find.widgetWithText(FilterChip, AppStrings('ar').packCatRolls),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(ProductCard, skipOffstage: false), findsOneWidget);
      expect(find.text(products.first.nameAr), findsWidgets);

      await tester.tap(find.widgetWithText(FilterChip, AppStrings('ar').all));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.byType(ProductCard, skipOffstage: false).evaluate().length,
        15,
      );
    });

    testWidgets('search narrows results + empty state', (tester) async {
      await pumpCatalog(tester);

      // TASK 34-P3: search is debounced 250ms — advance the fake clock.
      await tester.enterText(find.byType(TextField), 'zipper');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(ProductCard, skipOffstage: false), findsNWidgets(4));

      await tester.enterText(find.byType(TextField), 'لا يوجد شيء');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(AppStrings('ar').packNoResults), findsOneWidget);
    });

    testWidgets('card tap pushes the detail page with spec rows', (
      tester,
    ) async {
      await pumpCatalog(tester);

      await tester.tap(
        find
            .descendant(
              of: find.byType(ProductCard),
              matching: find.text(products.first.nameAr),
            )
            .first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));

      final str = AppStrings('ar');
      expect(find.text(str.packDetailSpecs), findsOneWidget);
      expect(
        find.text(str.packSpecLayers),
        findsOneWidget,
      ); // rolls carry layers
      expect(find.text('1–5'), findsOneWidget);
      expect(find.text(str.packLaminateTitle), findsOneWidget);
      expect(find.text('BOPP'), findsOneWidget);
      expect(find.text(str.packCtaQuote), findsOneWidget);
    });

    testWidgets('detail CTA lands on the builder tab', (tester) async {
      await pumpCatalog(tester);

      await tester.tap(
        find
            .descendant(
              of: find.byType(ProductCard),
              matching: find.text(products.first.nameAr),
            )
            .first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.text(AppStrings('ar').packCtaQuote));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));

      // /builder is the real 9-step wizard since phase 3 (no coming-soon
      // placeholder) — assert the wizard footer + the product hand-off chip.
      final str = AppStrings('ar');
      expect(
        find.text('${str.packBuilderFrom} ${products.first.slug}'),
        findsOneWidget,
      );
      expect(find.widgetWithText(FilledButton, str.packNext), findsOneWidget);
    });

    testWidgets('unknown slug renders 404', (tester) async {
      final router = buildPackRouter();
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('ar'), Locale('en')],
          locale: const Locale('ar'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      router.go('/catalog/no-such-format');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));

      // TASK 34-S16 shape (shop): the unknown slug renders the localized
      // not-found view (message + #slug + back CTA), never a bare '404'.
      final str = AppStrings('ar');
      expect(find.text(str.packNoResults), findsOneWidget);
      expect(find.text('#no-such-format'), findsOneWidget);
      expect(find.text(str.back), findsOneWidget);
    });
  });
}
