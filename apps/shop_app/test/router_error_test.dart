import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/shared/routing/router.dart';

/// TASK 34-S8: unknown routes render the production [shopErrorPage] —
/// localized body under an AdawyAppBar, with a go-home CTA.
void main() {
  testWidgets('unknown route → localized not-found + go-home works', (t) async {
    // Minimal router reusing the PRODUCTION errorBuilder; /home is a plain
    // marker so the CTA's go() is observable without the full shell.
    final router = GoRouter(
      initialLocation: '/does-not-exist',
      routes: [
        GoRoute(
          path: '/home',
          builder: (_, _) => const Scaffold(body: Text('HOME-MARKER')),
        ),
      ],
      errorBuilder: shopErrorPage,
    );
    await t.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
      ),
    );
    await t.pumpAndSettle();

    // Localized body (no bare '404' text anywhere) under the standard bar.
    expect(find.text(const AppStrings('ar').shopNoResults), findsOneWidget);
    expect(find.text('404'), findsNothing);
    expect(find.byIcon(Icons.search_off_rounded), findsOneWidget);

    // The way home actually lands on /home.
    await t.tap(find.text(const AppStrings('ar').shopNavHome));
    await t.pumpAndSettle();
    expect(find.text('HOME-MARKER'), findsOneWidget);
    expect(find.text(const AppStrings('ar').shopNoResults), findsNothing);
  });
}
