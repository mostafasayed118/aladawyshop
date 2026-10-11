import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/features/catalog/presentation/pages/about_page.dart';

/// FIX-WAVE C-1: AboutPage smoke  the identity about page renders and
/// survives a scroll pass with ZERO overflow exceptions (flutter_test
/// promotes RenderFlex overflow to a thrown error, so a clean bounded
/// pump/scroll pass IS the gate; shop_theme_locale_smoke precedent).
/// Args-only static content: no cubit, no providers beyond the router
/// (AdawyAppBar's context.canPop needs A router  one-route test GoRouter).
///
/// CLOCKS: bounded 20ms pumps only  no pumpAndSettle anywhere (uniform
/// discipline near animations).
void main() {
  final str = AppStrings('ar');

  Widget harness() => MaterialApp.router(
    routerConfig: GoRouter(
      initialLocation: '/home/about',
      routes: [
        GoRoute(path: '/home/about', builder: (_, _) => const AboutPage()),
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

  testWidgets('AboutPage renders + scrolls clean (no overflow)', (t) async {
    await t.pumpWidget(harness());
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }

    // The title block renders (app bar title + the eyebrow echo it in AR).
    expect(find.text(str.aboutHeadline), findsOneWidget);
    expect(find.text(str.aboutNav), findsWidgets);

    // Scroll pass: down through the whole body, then back  every frame
    // must stay overflow-clean.
    for (var i = 0; i < 8; i++) {
      await t.drag(find.byType(ListView), const Offset(0, -400));
      await t.pump(const Duration(milliseconds: 20));
      await t.pump(const Duration(milliseconds: 20));
    }
    for (var i = 0; i < 8; i++) {
      await t.drag(find.byType(ListView), const Offset(0, 1600));
      await t.pump(const Duration(milliseconds: 20));
      await t.pump(const Duration(milliseconds: 20));
    }
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 20));
  });
}
