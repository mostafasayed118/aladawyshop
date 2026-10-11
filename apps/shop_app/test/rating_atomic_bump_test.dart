import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shop_app/features/rating/data/rating_prefs.dart';
import 'package:shop_app/features/rating/domain/rating_gate.dart';
import 'package:shop_app/features/rating/presentation/rating_prompt_card.dart';
import 'package:shop_app/features/rating/review_prompter.dart';

/// R-FIX-2: the ATOMIC success-counter bump. Pins (1) the serialized
/// read-modify-write in [RatingPrefs.bumpSuccessCount]  concurrent bumps
/// can no longer lose an increment  and (2) the coordinator's dual path:
/// a provided `bumpSuccessCount` replaces the legacy pair, while a null
/// one runs the EXACT legacy read+1+write (frozen callers keep passing).
/// Mock-backed prefs; zero platform channels.

class _LegacySeams {
  int reads = 0;
  int writes = 0;

  Future<int> read() async {
    reads++;
    return 2;
  }

  Future<void> write(int count) async => writes++;
}

class _FakePrompter implements ReviewPrompter {
  int calls = 0;

  @override
  Future<void> requestReview() async => calls++;
}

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
  TestWidgetsFlutterBinding.ensureInitialized();

  final str = const AppStrings('ar');
  final fixedNow = DateTime(2026, 10, 11, 12);
  const store = RatingPrefs();

  // MUST be the first test in the file (declaration order): the premise is
  // an UNMOCKED prefs channel  any earlier setMockInitialValues installs
  // the mock platform store process-wide and the premise dies.
  test(
    'plugin-less env (unmocked channel): bump reads defaults, still returns '
    'the next count (fail-closed parity)',
    () async {
      final next = await store.bumpSuccessCount();
      expect(next, 1);
    },
  );

  group('RatingPrefs.bumpSuccessCount  the serialized section', () {
    test('concurrent bumps serialize: no increment is lost', () async {
      SharedPreferences.setMockInitialValues({});
      final results = await Future.wait(<Future<int>>[
        store.bumpSuccessCount(),
        store.bumpSuccessCount(),
        store.bumpSuccessCount(),
      ]);
      expect(results, <int>[1, 2, 3]);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt(RatingPrefs.kSuccessCountKey), 3);
    });

    test('a single bump round-trips under the pinned key', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final next = await store.bumpSuccessCount();
      expect(next, 1);
      expect(await store.readSuccessCount(), 1);
    });
  });

  group('maybePromptRating  the atomic vs legacy count paths', () {
    Future<void> pumpSteps(WidgetTester t, {int steps = 3}) async {
      for (var i = 0; i < steps; i++) {
        await t.pump(const Duration(milliseconds: 20));
      }
    }

    testWidgets('the ATOMIC path: bump drives the count, the legacy pair is '
        'untouched, the 3rd landing shows', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'rating.success_count': 2,
      });
      final prompter = _FakePrompter();
      final legacy = _LegacySeams();
      await tester.pumpWidget(
        _host(
          (context) => maybePromptRating(
            context,
            prompter: prompter,
            readSuccessCount: legacy.read,
            writeSuccessCount: legacy.write,
            readGateState: () async => const RatingGateState(),
            writeLastAskedAt: (_) async {},
            writeNeverAsk: () async {},
            bumpSuccessCount: store.bumpSuccessCount,
            clock: () => fixedNow,
          ),
        ),
      );
      await tester.tap(find.text('GO'));
      await pumpSteps(tester);
      // The show decision rides the ATOMIC count (2 -> 3).
      expect(find.text(str.ratingPromptTitle), findsOneWidget);
      expect(legacy.reads, 0);
      expect(legacy.writes, 0);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt(RatingPrefs.kSuccessCountKey), 3);
    });

    testWidgets('the NULL-param path is legacy-identical: read+1+write, no '
        'bump', (tester) async {
      final prompter = _FakePrompter();
      final legacy = _LegacySeams();
      await tester.pumpWidget(
        _host(
          (context) => maybePromptRating(
            context,
            prompter: prompter,
            readSuccessCount: legacy.read,
            writeSuccessCount: legacy.write,
            readGateState: () async => const RatingGateState(),
            writeLastAskedAt: (_) async {},
            writeNeverAsk: () async {},
            // NO bumpSuccessCount  the frozen callers' shape.
            clock: () => fixedNow,
          ),
        ),
      );
      await tester.tap(find.text('GO'));
      await pumpSteps(tester);
      expect(find.text(str.ratingPromptTitle), findsOneWidget);
      expect(legacy.reads, 1);
      expect(legacy.writes, 1);
    });
  });
}
