import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:group_app/features/search/presentation/pages/search_page.dart';
import 'package:group_app/injection.dart';
import 'test_supabase_config.dart';

/// R2 wiring gate (UI-KIT-R1 adoption) for the search page: the
/// no-results surface carries the shared AdawyEmptyState whose CTA routes
/// the home tab (existing route, tab switch = go — HARD RULE 3).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initDI(supabaseOverride: testSupabase);
  });

  testWidgets(
    'empty search results render EmptyState; CTA routes the home tab',
    (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      final str = AppStrings('ar');
      final router = GoRouter(
        initialLocation: '/search',
        routes: [
          GoRoute(path: '/search', builder: (_, _) => const SearchPage()),
          GoRoute(
            path: '/home',
            builder: (_, _) => const Scaffold(body: Text('HOME-PROBE')),
          ),
        ],
      );
      await tester.pumpWidget(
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
      // Bundled content loads a few frames after the first pump (rootBundle
      // serves pubspec assets inside widget tests — content_test precedent).
      for (
        var i = 0;
        i < 10 && find.byType(TextField).evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(TextField), findsOneWidget);

      // TASK 34-P3: the query commits after the 250ms debounce.
      await tester.enterText(find.byType(TextField), 'zzzz-no-match');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(AdawyEmptyState), findsOneWidget);
      expect(find.text(str.groupSearchEmpty), findsOneWidget);
      expect(find.text(str.commonEmptyCta), findsOneWidget);

      await tester.tap(find.text(str.commonEmptyCta));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('HOME-PROBE'), findsOneWidget);
    },
  );
}
