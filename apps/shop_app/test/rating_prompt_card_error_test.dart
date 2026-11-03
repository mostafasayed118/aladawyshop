import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/rating/presentation/rating_prompt_card.dart';
import 'package:shop_app/features/rating/review_prompter.dart';

/// R-FIX-1: the 'rate now' path SWALLOWS the native-prompt error at the
/// card  the mirror of store_launcher's documented swallow. The real
/// InAppReview impl throws on devices without Play services; before the
/// fix the fire-and-forget call escaped as an unhandled zone error. The
/// ask is still recorded (disclosed: a failed native ask spends the 14-day
/// cooldown) and the dialog still closes  the clean test end IS the pin
/// (a throwing requestReview used to fail testWidgets right here).
class _ThrowingPrompter implements ReviewPrompter {
  int calls = 0;

  @override
  Future<void> requestReview() async {
    calls++;
    throw StateError('no Play services (the real impl throws here)');
  }
}

class _Seams {
  final List<DateTime> asked = [];
  bool neverAsked = false;

  Future<void> ask(DateTime t) async => asked.add(t);
  Future<void> never() async => neverAsked = true;
}

/// Minimal harness: a bare MaterialApp + one button that runs [action] with
/// a context BELOW the Localizations (rating_prompt_card_test's shape).
Widget _host(Future<void> Function(BuildContext context) action) => MaterialApp(
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar'), Locale('en')],
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: FilledButton(
          onPressed: () => action(context),
          child: const Text('GO'),
        ),
      ),
    ),
  ),
);

void main() {
  final str = const AppStrings('ar');
  final fixedNow = DateTime(2026, 10, 11, 12);

  testWidgets(
    'a throwing native prompt is swallowed: dialog closes, ask records',
    (tester) async {
      final prompter = _ThrowingPrompter();
      final seams = _Seams();
      await tester.pumpWidget(
        _host(
          (context) => showRatingPromptDialog(
            context,
            prompter: prompter,
            recordAsked: () => seams.ask(fixedNow),
            recordNeverAsk: seams.never,
          ),
        ),
      );
      await tester.tap(find.text('GO'));
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(find.text(str.ratingPromptTitle), findsOneWidget);

      await tester.tap(find.text(str.ratingPromptYes));
      for (
        var i = 0;
        i < 10 && find.text(str.ratingPromptTitle).evaluate().isNotEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(find.text(str.ratingPromptTitle), findsNothing);
      expect(prompter.calls, 1);
      // The ask STILL anchors the cooldown (disclosed secondary behavior).
      expect(seams.asked, [fixedNow]);
      expect(seams.neverAsked, isFalse);
    },
  );
}
