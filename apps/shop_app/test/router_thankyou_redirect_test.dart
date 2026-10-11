import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/shared/routing/router.dart';

/// Q-FIX-24: the `/home/thank-you` deep-link guard. A missing/empty `id`
/// query used to build ThankYouPage with `quoteId: ''` (empty order number
/// + a broken WhatsApp share text); the route now redirects to `/home`
/// (the receipt's unknown-id escape precedent). Router-scoped harness:
/// ONLY the production [thankYouRoute] definition + a /home marker —
/// never the full production shell (router_error_test precedent).
void main() {
  final str = const AppStrings('ar');

  Future<void> pumpRouter(WidgetTester t, String initialLocation) async {
    final router = GoRouter(
      initialLocation: initialLocation,
      routes: [
        GoRoute(
          path: '/home',
          builder: (_, _) => const Scaffold(body: Text('HOME-MARKER')),
        ),
        thankYouRoute,
      ],
    );
    addTearDown(router.dispose);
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
  }

  testWidgets('deep link WITHOUT an id redirects to /home', (t) async {
    await pumpRouter(t, '/home/thank-you');
    expect(find.text('HOME-MARKER'), findsOneWidget);
    expect(find.text(str.thankYouTitle), findsNothing);
  });

  testWidgets('deep link with an EMPTY id redirects to /home', (t) async {
    await pumpRouter(t, '/home/thank-you?id=');
    expect(find.text('HOME-MARKER'), findsOneWidget);
    expect(find.text(str.thankYouTitle), findsNothing);
  });

  testWidgets('deep link WITH an id renders the thank-you page', (t) async {
    await pumpRouter(t, '/home/thank-you?id=Q-123');
    // The page renders: title (AppBar + headline  the page uses it twice)
    // + the verbatim order number.
    expect(find.text(str.thankYouTitle), findsExactly(2));
    expect(find.text('Q-123'), findsOneWidget);
    expect(find.text('HOME-MARKER'), findsNothing);
  });

  test('pure guard: null/empty → /home, present id → proceed', () {
    expect(thankYouRedirect(null), '/home');
    expect(thankYouRedirect(''), '/home');
    expect(thankYouRedirect('Q-123'), isNull);
  });
}
