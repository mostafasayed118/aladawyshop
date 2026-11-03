import 'package:adawy_l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/app.dart';
import 'package:group_app/features/chat/data/chat_cache.dart';
import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/features/catalog/presentation/pages/pack_product_detail_page.dart';
import 'package:group_app/features/catalog/presentation/pages/shop_item_detail_page.dart';
import 'package:group_app/features/catalog/presentation/widgets/product_card.dart';
import 'package:group_app/features/search/presentation/pages/search_page.dart';
import 'package:group_app/injection.dart';
import 'package:group_app/features/notifications/data/notifications_cache.dart';

import 'fakes/fake_unread_chat_cache.dart';
import 'test_supabase_config.dart';

/// G3 UI smoke (pack phase-6 pattern, phone viewport 1170x2532 @ dpr 3):
/// the home "our work" strip renders, a product card tap lands on the
/// right detail page, and the global search flow (open -> query -> hits).
/// Overflow exceptions fail automatically; never pumpAndSettle (AGENTS §2).
void main() {
  setUpAll(() async {
    await initDI(supabaseOverride: testSupabase);
    if (sl.isRegistered<ChatCache>()) sl.unregister<ChatCache>();
    sl.registerLazySingleton<ChatCache>(
      () => FakeUnreadChatCache(sl<ChatDatabase>()),
    );
    if (sl.isRegistered<NotificationsCache>()) {
      sl.unregister<NotificationsCache>();
    }
    sl.registerLazySingleton<NotificationsCache>(
      () => FakeUnreadNotificationsCache(sl<ChatDatabase>()),
    );
  });

  Future<void> pumpHomeEn(WidgetTester tester) async {
    // Tall phone viewport (1170x6300 @ dpr 3 = 390x2100 logical)  the
    // default 800x600 surface leaves the our-work strip below the fold of
    // the lazy home ListView, so its cards/labels are never built.
    tester.view.physicalSize = const Size(1170, 6300);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const GroupApp());
    // Hero tween + stats count-up + BOTH content loads (group + catalog).
    await tester.pump(const Duration(milliseconds: 1800));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('EN'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('our-work strip renders featured products, card tap opens '
      'pack detail', (tester) async {
    await pumpHomeEn(tester);
    final str = AppStrings('en');

    expect(find.text(str.groupOurWorkSection), findsOneWidget);
    // The strip is a lazy HORIZONTAL list  at phone width only ~3 of the
    // 8 cards (4 pack + 4 shop best sellers) are built; the full 4+4
    // composition is guarded by catalog_test (data layer).
    expect(find.byType(ProductCard), findsWidgets);
    expect(find.text(str.groupSearchAll), findsOneWidget);

    // Tap the first card (flexible-rolls)  scoped, the strip is unique.
    await tester.tap(find.byType(ProductCard).first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    // The pack detail's SectionHeader (flutter_animate) mounts with the
    // ready state on the LAST pump  one more pump fires its zero-duration
    // Timer so teardown has nothing pending (deep_link_test lesson).
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(PackProductDetailPage), findsOneWidget);
    // ≥1: the name string legitimately repeats inside the detail page —
    // for THIS product the EN category label of 'rolls' is also
    // "Flexible rolls" (chip) and the appbar carries the name too.
    expect(find.text('Flexible rolls'), findsWidgets);
    // The laminate exploder section is on the page.
    expect(find.text(str.packLaminateTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('search flow: open, query, hits', (tester) async {
    await pumpHomeEn(tester);
    final str = AppStrings('en');

    await tester.tap(find.text(str.groupSearchAll));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(SearchPage), findsOneWidget);

    // enterText then pump BEFORE asserting  the cubit rebuild needs a
    // frame flush (AGENTS §2 stale-closure lesson). TASK 34-P3: the field
    // debounces 250ms before the cubit query lands.
    await tester.enterText(find.byType(TextField), 'tea');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Paper Tea Cup, 7 oz'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shop item detail renders price cards', (tester) async {
    await pumpHomeEn(tester);
    final str = AppStrings('en');

    // Route through search: query 'tea' narrows the grid to one card.
    await tester.tap(find.text(str.groupSearchAll));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField), 'tea');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Paper Tea Cup, 7 oz'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(ShopItemDetailPage), findsOneWidget);
    expect(find.textContaining(str.egp), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
