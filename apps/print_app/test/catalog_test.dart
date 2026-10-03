import 'package:adawy_l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:print_app/app.dart';
import 'package:print_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:print_app/features/catalog/presentation/widgets/product_card.dart';
import 'package:print_app/shared/data/mock_data.dart';
import 'package:print_app/shared/domain/print_models.dart';

void main() {
  group('PrintCatalogCubit', () {
    late PrintCatalogCubit cubit;
    setUp(() => cubit = PrintCatalogCubit());

    test('initial: all 12', () {
      expect(cubit.state.results.length, 12);
      expect(cubit.state.category, isNull);
      expect(cubit.state.isFiltered, isFalse);
    });

    test('category filters: 4 offset / 4 digital / 4 signage', () {
      cubit.filterBy(PrintCategory.offset);
      expect(cubit.state.results.length, 4);
      expect(
        cubit.state.results.every((p) => p.category == PrintCategory.offset),
        isTrue,
      );
      cubit.filterBy(PrintCategory.digital);
      expect(cubit.state.results.length, 4);
      cubit.filterBy(PrintCategory.signage);
      expect(cubit.state.results.length, 4);
      cubit.filterBy(null);
      expect(cubit.state.results.length, 12);
    });

    test('search "sticker" (EN) -> 1 product', () {
      cubit.search('sticker');
      expect(cubit.state.results.single.slug, 'die-cut-stickers');
      expect(cubit.state.isFiltered, isTrue);
    });

    test('search "ستيكرز" (AR) -> 1 product', () {
      cubit.search('ستيكرز');
      expect(cubit.state.results.length, 1);
    });

    test('combined filter + search: signage + roll -> 1', () {
      cubit.filterBy(PrintCategory.signage);
      cubit.search('roll');
      expect(cubit.state.results.single.slug, 'rollup-stands');
    });

    test('reset clears everything', () {
      cubit.filterBy(PrintCategory.digital);
      cubit.search('poster');
      cubit.reset();
      expect(cubit.state.results.length, 12);
      expect(cubit.state.isFiltered, isFalse);
    });
  });

  group('catalog page (widget)', () {
    // Tall standard-width viewport (390x2100 logical) so the whole lazy grid
    // builds and chip taps land where expected (recorded test lesson).
    void useTallView(WidgetTester tester) {
      tester.view.physicalSize = const Size(1170, 6300);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
    }

    Future<void> pumpCatalog(WidgetTester tester) async {
      useTallView(tester);
      await tester.pumpWidget(const PrintApp());
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text(AppStrings('ar').printNavCatalog));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('chips filter the grid (12 -> 4 -> 12)', (tester) async {
      await pumpCatalog(tester);

      expect(
        find.byType(ProductCard, skipOffstage: false).evaluate().length,
        12,
      );

      await tester.tap(
        find.widgetWithText(FilterChip, AppStrings('ar').printCatOffset),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(ProductCard, skipOffstage: false), findsNWidgets(4));
      expect(find.text(printProducts.first.nameAr), findsWidgets);

      await tester.tap(find.widgetWithText(FilterChip, AppStrings('ar').all));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.byType(ProductCard, skipOffstage: false).evaluate().length,
        12,
      );
    });

    testWidgets('search narrows results + empty state', (tester) async {
      await pumpCatalog(tester);

      // Search is debounced 250ms — advance the fake clock.
      await tester.enterText(find.byType(TextField), 'sticker');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(ProductCard, skipOffstage: false), findsNWidgets(1));

      await tester.enterText(find.byType(TextField), 'لا يوجد شيء');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(AppStrings('ar').printNoResults), findsOneWidget);
    });
  });
}
