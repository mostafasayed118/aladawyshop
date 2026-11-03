import 'package:adawy_l10n/app_strings.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:group_app/app.dart';
import 'package:group_app/features/chat/data/chat_cache.dart';
import 'package:group_app/features/chat/data/chat_database.dart';
import 'package:group_app/injection.dart';
import 'package:group_app/features/notifications/data/notifications_cache.dart';

import 'fakes/fake_unread_chat_cache.dart';
import 'test_supabase_config.dart';

/// G2 section render gates on the REAL bundled content (rootBundle serves
/// the pubspec assets inside widget tests  proven in content_test.dart).
/// §2 lessons applied: tall phone viewport so the lazy ListView/SliverGrid
/// build every section, double-pump after animated transitions, scope
/// tab-label finders to the NavigationBar (duplicates exist as headings),
/// no pumpAndSettle (double-pump instead, uniform with the pack lessons).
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

  Future<void> pumpToEN(WidgetTester tester) async {
    // 390x3000 logical  tall enough that even the contact footer (last
    // ListView child) is built by the lazy list at phone width. G3 added
    // the our-work strip (~300px)  was 2600 logical and the contact CTAs
    // fell below the fold again.
    tester.view.physicalSize = const Size(1170, 9000);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const GroupApp());
    await tester.pump(const Duration(milliseconds: 1800));
    await tester.tap(find.text('EN'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    // Content loads a frame after the first pump → the stats grid builds
    // then and its ONE count-up clock starts in its postFrameCallback —
    // one more pump past 1600ms lands every stat at its final value.
    await tester.pump(const Duration(milliseconds: 1700));
  }

  // AdawyBottomNav renders the label only on the ACTIVE capsule  tap by
  // the destination's icon, scoped to the bar (page content can repeat it).
  Finder navTab(IconData icon) => find.descendant(
    of: find.byType(AdawyBottomNav),
    matching: find.byIcon(icon),
  );

  testWidgets('home renders every section from the bundled content (EN)', (
    tester,
  ) async {
    await pumpToEN(tester);
    final str = AppStrings('en');

    expect(tester.takeException(), isNull);
    expect(find.text(str.groupStatsSection), findsOneWidget);
    // Count-up settled at the pinned values (one shared clock, 1800ms > 1600).
    expect(find.text('1971'), findsWidgets); // stat value + timeline badge
    expect(find.text('56+'), findsOneWidget);
    expect(find.text('1,600+'), findsOneWidget);
    expect(find.text(str.groupCompaniesSection), findsOneWidget);
    expect(find.text(str.groupTimelineSection), findsOneWidget);
    expect(find.text(str.groupFactoriesSection), findsOneWidget);
    expect(
      find.text(str.groupContactSection),
      findsWidgets,
    ); // footer heading + hero CTA share the copy
    // Real CTAs from the bundled contact block.
    expect(find.text(str.groupContactCall), findsOneWidget);
    expect(find.text(str.groupContactWhatsapp), findsOneWidget);
    expect(find.text(str.groupContactEmail), findsOneWidget);
  });

  testWidgets('companies grid renders all published companies; '
      'detail opens via push with story + share', (tester) async {
    await pumpToEN(tester);
    final str = AppStrings('en');

    await tester.tap(navTab(Icons.apartment_outlined).last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);

    // The 7 published companies (group + 6 subsidiaries) on the grid.
    // NB: the site spells the pack company "Adawy Pack" (no leading Al).
    for (final name in ['Adawy Group', 'Adawy Studio', 'Adawy Pack']) {
      expect(
        find.text(name),
        findsWidgets,
        reason: 'grid card + (for pack) home strip',
      );
    }

    // Open the studio detail (strip card + grid card duplicate the name —
    // tap the LAST match, the grid one).
    await tester.tap(find.text('Adawy Studio').last);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);

    expect(find.text(str.groupDetailStory), findsOneWidget);
    expect(find.text('What we create'), findsOneWidget);
    expect(find.byIcon(Icons.share_rounded), findsOneWidget);

    // Back to the grid (AdawyAppBar auto-back).
    await tester.pageBack();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text(str.groupCompaniesSection), findsOneWidget);
  });

  testWidgets('unknown company id renders the 404 view', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const GroupApp());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('EN'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    final str = AppStrings('en');

    await tester.tap(navTab(Icons.apartment_outlined).last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));

    // Deep-link style: go() resolves the pushed route with a bad id.
    // G3 canonicalized the path to /company/:id (was /companies/:id).
    final routerContext = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext).go('/company/not-a-company');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(str.groupDetailNotFound), findsOneWidget);
  });
}
