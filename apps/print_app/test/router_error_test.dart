import 'package:adawy_l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:print_app/shared/routing/router.dart';

/// 404 paths: an unknown product slug renders the localized not-found view
/// (never a bare '404'), and an unknown top-level route hits the router
/// errorBuilder with a way home.
void main() {
  testWidgets('unknown slug renders the localized not-found view', (
    tester,
  ) async {
    final router = buildPrintRouter();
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

    // Deep-link straight into an unknown slug (empty push stack).
    router.go('/catalog/no-such-print');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));

    final str = AppStrings('ar');
    expect(find.text(str.printNoResults), findsOneWidget);
    expect(find.text('#no-such-print'), findsOneWidget);
    expect(find.text(str.back), findsOneWidget);
  });

  testWidgets('unknown top-level route: errorBuilder offers a way home', (
    tester,
  ) async {
    final router = buildPrintRouter();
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

    router.go('/definitely/not/a/route');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));

    final str = AppStrings('ar');
    expect(find.text(str.printNoResults), findsOneWidget);
    expect(find.widgetWithText(FilledButton, str.printNavHome), findsOneWidget);
  });
}
