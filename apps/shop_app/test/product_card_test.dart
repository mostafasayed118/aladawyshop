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
import 'package:shop_app/shared/domain/pricing.dart';

/// D1/Path-A gate: the card carries the real bundled photo (correct asset
/// path, downscaled decode) and degrades to the gradient-icon fallback when
/// a path is missing — never a red error box.
void main() {
  late AppDatabase db;
  late List<Product> all;

  setUpAll(() async {
    db = AppDatabase(NativeDatabase.memory());
    await seedSupplies(db, CompanyConfig('supplies'));
    all = await ProductRepository(db: db, company: CompanyConfig('supplies')).all();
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

  testWidgets('renders Image with the seeded asset path (bestSeller overlay)',
      (t) async {
    final tea = all.firstWhere((p) => p.code == '59'); // bestSeller, باكو
    await t.pumpWidget(harness(tea));
    await t.pumpAndSettle();

    final img = t.widget<Image>(find.byType(Image));
    // cacheWidth wraps the provider in ResizeImage — unwrap to the asset.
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

    // The gradient-icon fallback replaced the photo — no crash, no red box.
    expect(find.byIcon(Icons.inventory_2_rounded), findsOneWidget);
    expect(find.byType(Image), findsOneWidget); // Image widget still mounted
  });
}
