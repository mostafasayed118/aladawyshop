import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/rating/domain/rating_gate.dart';
import 'package:shop_app/features/rating/presentation/rating_prompt_card.dart';
import 'package:shop_app/features/rating/review_prompter.dart';

/// TIPS-2  the rating pre-screen card + the success-point coordinator,
/// pumped DIRECTLY over a minimal harness (NO production router/shell,
/// house test discipline). Small ~20ms pumps only (the dialog route
/// animates  no pumpAndSettle); every seam is faked  no platform channels.

class _FakeReviewPrompter implements ReviewPrompter {
  int calls = 0;
  @override
  Future<void> requestReview() async => calls++;
}

class _Seams {
  int count = 0;
  int countWrites = 0;
  RatingGateState state = const RatingGateState();
  final List<DateTime> asked = [];
  bool neverAsked = false;

  Future<int> read() async => count;
  Future<void> write(int c) async {
    count = c;
    countWrites++;
  }

  Future<RatingGateState> readState() async => state;
  Future<void> ask(DateTime t) async => asked.add(t);
  Future<void> never() async => neverAsked = true;
}

/// Minimal harness: a bare MaterialApp + one button that runs [action] with
/// a context BELOW the Localizations (the coordinator/dialog entry shape).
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

  Future<void> pumpSteps(WidgetTester t, {int steps = 3}) async {
    for (var i = 0; i < steps; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> pumpUntilGone(WidgetTester t, Finder finder) async {
    for (var i = 0; i < 10 && finder.evaluate().isNotEmpty; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
    expect(finder, findsNothing);
  }

  Future<(_FakeReviewPrompter, _Seams)> pumpDialog(WidgetTester tester) async {
    final prompter = _FakeReviewPrompter();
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
    await pumpSteps(tester);
    return (prompter, seams);
  }

  testWidgets('the pre-screen renders title, body and the 3 actions', (
    tester,
  ) async {
    await pumpDialog(tester);
    expect(find.text(str.ratingPromptTitle), findsOneWidget);
    expect(find.text(str.ratingPromptBody), findsOneWidget);
    expect(find.text(str.ratingPromptYes), findsOneWidget);
    expect(find.text(str.ratingPromptLater), findsOneWidget);
    expect(find.text(str.ratingPromptNever), findsOneWidget);
  });

  testWidgets('rate now: fires the native prompt, records the ask, closes', (
    tester,
  ) async {
    final (prompter, seams) = await pumpDialog(tester);
    await tester.tap(find.text(str.ratingPromptYes));
    await pumpUntilGone(tester, find.text(str.ratingPromptTitle));
    expect(prompter.calls, 1);
    expect(seams.asked, [fixedNow]);
    expect(seams.neverAsked, isFalse);
  });

  testWidgets('later: records the ask WITHOUT the native prompt, closes', (
    tester,
  ) async {
    final (prompter, seams) = await pumpDialog(tester);
    await tester.tap(find.text(str.ratingPromptLater));
    await pumpUntilGone(tester, find.text(str.ratingPromptTitle));
    expect(prompter.calls, 0);
    expect(seams.asked, [fixedNow]);
    expect(seams.neverAsked, isFalse);
  });

  testWidgets('never: records the permanent opt-out, closes', (tester) async {
    final (prompter, seams) = await pumpDialog(tester);
    await tester.tap(find.text(str.ratingPromptNever));
    await pumpUntilGone(tester, find.text(str.ratingPromptTitle));
    expect(prompter.calls, 0);
    expect(seams.asked, isEmpty);
    expect(seams.neverAsked, isTrue);
  });

  testWidgets('coordinator: increments FIRST, stays silent below threshold', (
    tester,
  ) async {
    final prompter = _FakeReviewPrompter();
    final seams = _Seams()..count = 1;
    await tester.pumpWidget(
      _host(
        (context) => maybePromptRating(
          context,
          prompter: prompter,
          readSuccessCount: seams.read,
          writeSuccessCount: seams.write,
          readGateState: seams.readState,
          writeLastAskedAt: seams.ask,
          writeNeverAsk: seams.never,
          clock: () => fixedNow,
        ),
      ),
    );
    await tester.tap(find.text('GO'));
    await pumpSteps(tester);
    expect(find.text(str.ratingPromptTitle), findsNothing);
    expect(seams.count, 2); // 1 + 1  persisted BEFORE the silent decision
    expect(seams.countWrites, 1);
    expect(prompter.calls, 0);
    expect(seams.asked, isEmpty);
  });

  testWidgets(
    'coordinator: the 3rd submit shows, the ask anchors to the clock',
    (tester) async {
      final prompter = _FakeReviewPrompter();
      final seams = _Seams()..count = 2;
      await tester.pumpWidget(
        _host(
          (context) => maybePromptRating(
            context,
            prompter: prompter,
            readSuccessCount: seams.read,
            writeSuccessCount: seams.write,
            readGateState: seams.readState,
            writeLastAskedAt: seams.ask,
            writeNeverAsk: seams.never,
            clock: () => fixedNow,
          ),
        ),
      );
      await tester.tap(find.text('GO'));
      await pumpSteps(tester);
      expect(seams.count, 3); // increment first, then decide
      expect(find.text(str.ratingPromptTitle), findsOneWidget);
      await tester.tap(find.text(str.ratingPromptYes));
      await pumpUntilGone(tester, find.text(str.ratingPromptTitle));
      expect(prompter.calls, 1);
      expect(seams.asked, [fixedNow]); // the coordinator's clock instant
    },
  );

  testWidgets('coordinator: neverAsk short-circuits without showing', (
    tester,
  ) async {
    final prompter = _FakeReviewPrompter();
    final seams = _Seams()
      ..count = 10
      ..state = const RatingGateState(neverAsk: true);
    await tester.pumpWidget(
      _host(
        (context) => maybePromptRating(
          context,
          prompter: prompter,
          readSuccessCount: seams.read,
          writeSuccessCount: seams.write,
          readGateState: seams.readState,
          writeLastAskedAt: seams.ask,
          writeNeverAsk: seams.never,
          clock: () => fixedNow,
        ),
      ),
    );
    await tester.tap(find.text('GO'));
    await pumpSteps(tester);
    expect(find.text(str.ratingPromptTitle), findsNothing);
    expect(seams.count, 11); // the count still increments first
    expect(seams.asked, isEmpty);
    expect(seams.neverAsked, isFalse); // the stored opt-out is untouched
  });
}
