import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:group_app/injection.dart';
import 'test_supabase_config.dart';
import 'package:group_app/shared/routing/build_group_router.dart';
import 'package:group_app/shared/routing/deep_links.dart';

/// G3 deep-link gates: the `adawy://app/<route>` form maps 1:1 onto the
/// GoRouter paths (see deep_links.dart for WHY the host must be the
/// constant 'app'), foreign URIs are rejected, and the parsed path
/// actually renders the right detail page through the real router.
void main() {
  setUpAll(() async {
    await initDI(supabaseOverride: testSupabase);
  });

  group('deepLinkPath (pure parsing)', () {
    test('adawy://app/<route> -> in-app path', () {
      expect(
        deepLinkPath(Uri.parse('adawy://app/product/pack/stand-up-pouch')),
        '/product/pack/stand-up-pouch',
      );
      expect(
        deepLinkPath(Uri.parse('adawy://app/company/pack')),
        '/company/pack',
      );
      expect(deepLinkPath(Uri.parse('adawy://app')), '/');
    });

    test('foreign URIs rejected', () {
      // Host carries the first segment on custom schemes — NOT ours.
      expect(
        deepLinkPath(Uri.parse('adawy://product/pack/stand-up-pouch')),
        isNull,
      );
      expect(
        deepLinkPath(Uri.parse('https://adawy.com/product/pack/x')),
        isNull,
      );
      expect(deepLinkPath(Uri.parse('adawy://other/product/x')), isNull);
    });
  });

  group('deep-link route chain (real router, EN locale)', () {
    Future<GoRouter> pump(WidgetTester tester, String location) async {
      // Tall viewport (AGENTS.md §2 lesson): the default 800x600 surface
      // is fully covered by the detail hero image, and a lazy ListView
      // never builds below-the-fold texts (name/price) for assertions.
      tester.view.physicalSize = const Size(1170, 6300);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      final router = buildGroupRouter();
      await tester.pumpWidget(
        MaterialApp.router(
          locale: const Locale('en'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          routerConfig: router,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      router.go(location);
      // Content loads a frame after the first pump (G2 lesson).
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
      // SectionHeader (adawy_ui) uses flutter_animate, which schedules a
      // zero-duration Timer on mount — one more pump fires it so teardown
      // has no pending timers.
      await tester.pump(const Duration(milliseconds: 500));
      return router;
    }

    testWidgets('pack product renders by slug', (tester) async {
      await pump(tester, '/product/pack/stand-up-pouch');
      expect(find.text('Stand-up pouch'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shop item renders by code', (tester) async {
      await pump(tester, '/product/supplies/59');
      expect(find.text('Paper Tea Cup, 7 oz'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('unknown slug -> in-page 404, not a crash', (tester) async {
      await pump(tester, '/product/pack/not-a-real-slug');
      expect(find.text(AppStrings('en').groupProductNotFound), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('unknown tenant -> localized not-found, not a crash', (
      tester,
    ) async {
      await pump(tester, '/product/studio/anything');
      // TASK 34-S8 shape (shop/pack): the plain '404' became the localized
      // not-found view with a way home (the Home token appears twice —
      // app bar title + CTA).
      final str = AppStrings('en');
      expect(find.text(str.groupNotFound), findsOneWidget);
      expect(find.text(str.groupGoHome), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
