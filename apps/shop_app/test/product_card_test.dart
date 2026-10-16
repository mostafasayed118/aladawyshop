import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/features/catalog/presentation/widgets/product_card.dart';
import 'package:shop_app/shared/data/pricing_strategies.dart';

/// D1/Path-A gate: the card carries the real bundled photo (correct asset
/// path, downscaled decode) and degrades to the gradient-icon fallback when
/// a path is missing  never a red error box.
void main() {
  late AppDatabase db;
  late List<Product> all;

  setUpAll(() async {
    db = AppDatabase(NativeDatabase.memory());
    await seedSupplies(db, CompanyConfig('supplies'));
    all = await ProductRepository(
      db: db,
      company: CompanyConfig('supplies'),
    ).all();
  });

  tearDownAll(() async => db.close());

  Widget harness(Product p) => MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(
      body: SizedBox(
        width: 200,
        height: 320,
        child: ProductCard(
          product: p,
          strategy: RetailStrategy(),
          onTap: () {},
        ),
      ),
    ),
  );

  testWidgets('renders Image with the seeded asset path (bestSeller overlay)', (
    t,
  ) async {
    final tea = all.firstWhere((p) => p.code == '59'); // bestSeller, باكو
    await t.pumpWidget(harness(tea));
    await t.pumpAndSettle();

    final img = t.widget<Image>(find.byType(Image));
    // cacheWidth wraps the provider in ResizeImage  unwrap to the asset.
    final provider = img.image;
    final asset = provider is ResizeImage
        ? provider.imageProvider as AssetImage
        : provider as AssetImage;
    expect(asset.assetName, tea.imagePath);
    expect(asset.assetName, 'assets/products/59.webp');
    // cacheWidth is on => the provider is ResizeImage (downscaled decode).
    expect(provider, isA<ResizeImage>());
    // Site-style badge stays readable over the photo.
    expect(find.text(const AppStrings('ar').bestSeller), findsOneWidget);
  });

  testWidgets('errorBuilder fallback fires on a missing asset', (t) async {
    final broken = all
        .firstWhere((p) => p.code == '59')
        .copyWith(imagePath: 'assets/products/NOPE.webp');
    await t.pumpWidget(harness(broken));
    await t.pumpAndSettle();

    // The gradient-icon fallback replaced the photo  no crash, no red box.
    expect(find.byIcon(Icons.inventory_2_rounded), findsOneWidget);
    // The fallback chain keeps its Image widgets mounted (failed asset leg +
    // failed network leg), only the rendered leaf is the fallback.
    expect(find.byType(Image), findsWidgets);
  });

  // ── wholesale badge (T1: DERIVED flag, never a stored column) ──
  // The rule is strictly `<`: foil 363 carries NO wholesale tier on the
  // website (handoff catalog.json: retail 60, retail-only  the old "60/60"
  // transcription was stale site data), so it must NOT carry the badge.
  // These tests pin that rule so a future "is not null" refactor fails loud.
  group('isWholesaleItem  derived rule', () {
    test('is true only when wholesale is strictly below retail', () {
      final tea = all.firstWhere((p) => p.code == '59'); // 30 / 28 on the shelf
      expect(tea.retailPrice, 30);
      expect(tea.wholesalePrice, 28);
      expect(tea.isWholesaleItem, isTrue);
    });

    test('is false when there is no wholesale tier (foil 363 retail-only)', () {
      final foil = all.firstWhere((p) => p.code == '363');
      // Website source of truth (handoff catalog.json): retail 60, NO
      // wholesale tier → retail-only shape, never re-priced to retail.
      expect(foil.retailPrice, 60);
      expect(foil.wholesalePrice, isNull);
      expect(foil.isWholesaleItem, isFalse);
    });

    test('is false when there is no wholesale tier at all', () {
      final noTier = all.firstWhere(
        (p) => p.wholesalePrice == null,
        orElse: () => all.first,
      );
      if (noTier.wholesalePrice == null) {
        expect(noTier.isWholesaleItem, isFalse);
      }
    });

    // Parity guard against the real shelf (D1: 19 of 53). If a seed edit moves
    // this number, the badge rule changed meaning  fail loudly, review, then
    // update the seed doc comment in the same commit.
    test('exactly 19 of the 53 seeded items are wholesale items', () {
      expect(all.length, 53);
      expect(all.where((p) => p.isWholesaleItem).length, 19);
    });
  });

  testWidgets('shows the wholesale badge on a discounted item', (t) async {
    final tea = all.firstWhere((p) => p.code == '59'); // 30 / 28
    await t.pumpWidget(harness(tea));
    await t.pumpAndSettle();

    expect(find.text(const AppStrings('ar').wholesaleItem), findsOneWidget);
    // CARD-UX: the price-row trending icon is GONE (the photo pill is the
    // one wholesale signal); retail mode (harness default) advertises the
    // real wholesale price under the retail one instead.
    expect(
      find.text(const AppStrings('ar').wholesalePriceHint('28 ج.م')),
      findsOneWidget,
    );
  });

  testWidgets('hides the wholesale badge when tiers are equal (fóil 60/60)', (
    t,
  ) async {
    final foil = all.firstWhere((p) => p.code == '363');
    await t.pumpWidget(harness(foil));
    await t.pumpAndSettle();

    expect(find.text(const AppStrings('ar').wholesaleItem), findsNothing);
    // No wholesale ADVANTAGE → no retail-mode hint either.
    expect(
      find.textContaining(const AppStrings('ar').wholesalePriceHint('')),
      findsNothing,
    );
  });
}
