import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/splash/presentation/splash_page.dart';

/// SPLASH-FIX WAVE  skip-path coverage (additive; splash_test.dart frozen):
/// C2 the exit-window tap (no rewind, no flash, completes), C3 the
/// reduced-motion skip (stop + immediate complete), C4 double-tap
/// idempotency (the second tap is a no-op).
///
/// Harness discipline mirrors splash_test.dart: ONLY
/// `MaterialApp(home: Scaffold(body: SplashOverlay))` is pumped, every pump
/// is a bounded 20 ms step, pumpAndSettle is forbidden near the controller.
class _Clock {
  final List<int> completions = <int>[];
  int elapsedMs = 0;

  Widget harness() => MaterialApp(
    home: Scaffold(
      body: SplashOverlay(onCompleted: () => completions.add(elapsedMs)),
    ),
  );

  Widget reducedHarness() => MediaQuery(
    data: const MediaQueryData(disableAnimations: true),
    child: MaterialApp(
      home: Scaffold(
        body: SplashOverlay(onCompleted: () => completions.add(elapsedMs)),
      ),
    ),
  );

  Future<void> pump(WidgetTester tester, int ms) async {
    const stepMs = 20;
    for (var pumped = 0; pumped < ms; pumped += stepMs) {
      elapsedMs += stepMs;
      await tester.pump(const Duration(milliseconds: stepMs));
    }
  }
}

/// The overlay's EXIT fade: the ONLY FadeTransition whose child is the exit
/// AnimatedBuilder (the hairline's wraps a ColoredBox; MaterialApp internals
/// own the rest). Its live value is the rewind/flash observable  the exit
/// only ever moves DOWN.
Animation<double> _exitOpacity(WidgetTester tester) =>
    tester
        .widget<FadeTransition>(
          find.byWidgetPredicate(
            (w) => w is FadeTransition && w.child is AnimatedBuilder,
          ),
        )
        .opacity;

/// Pumps until the exit window is observably OPEN (the fade first dips
/// below 1.0), so the tap lands inside it regardless of the controller's
/// start offset. Bounded; fails loudly if the window never opens.
Future<void> _pumpIntoExitWindow(WidgetTester tester, _Clock clock) async {
  for (var i = 0; i < 150; i++) {
    if (_exitOpacity(tester).value < 1.0 || clock.completions.isNotEmpty) break;
    await clock.pump(tester, 20);
  }
  expect(clock.completions, isEmpty, reason: 'the pass ended before the tap');
  expect(_exitOpacity(tester).value, lessThan(1.0));
}

void main() {
  group('SKIP-PATHS C2: tap inside the exit window', () {
    testWidgets('no rewind, no flash: the fade keeps falling, completes once', (
      tester,
    ) async {
      final clock = _Clock();
      await tester.pumpWidget(clock.harness());
      await _pumpIntoExitWindow(tester, clock);
      final before = _exitOpacity(tester).value;

      await tester.tap(find.byType(SplashOverlay));
      await clock.pump(tester, 20);

      // E1 regression: the old rewind snapped the curved value back to the
      // window start (opacity -> 1.0). The fix keeps the value on its way
      // down from exactly where the pass left it.
      expect(_exitOpacity(tester).value, lessThanOrEqualTo(before));

      // The 200ms tail plays out; completion fires exactly once.
      await clock.pump(tester, 400);
      expect(clock.completions, hasLength(1));
      expect(clock.elapsedMs, lessThan(2600));
    });
  });

  group('SKIP-PATHS C3: reduced-motion skip', () {
    testWidgets('tap stops the pass and completes immediately', (tester) async {
      final clock = _Clock();
      await tester.pumpWidget(clock.reducedHarness());
      await clock.pump(tester, 100);
      expect(clock.completions, isEmpty);

      await tester.tap(find.byType(SplashOverlay));
      await tester.pump();
      await tester.pump();

      // Immediate: well before the 600ms reduced pass would end on its own.
      expect(clock.completions, hasLength(1));
      expect(clock.completions.single, lessThanOrEqualTo(140));

      // And nothing fires again afterwards.
      await clock.pump(tester, 600);
      expect(clock.completions, hasLength(1));
    });
  });

  group('SKIP-PATHS C4: double-tap idempotency', () {
    testWidgets('the second tap mid-tail is a no-op', (tester) async {
      final clock = _Clock();
      await tester.pumpWidget(clock.harness());
      await clock.pump(tester, 300);

      // First skip (before the exit window): value jumps to the window
      // start, the 200ms tail plays.
      await tester.tap(find.byType(SplashOverlay));
      await clock.pump(tester, 40);
      final mid = _exitOpacity(tester).value;
      expect(mid, lessThan(1.0));

      // Second tap while the tail animates: no rewind, no restarted tail
      // (the fade keeps falling monotonically), exactly one completion.
      await tester.tap(find.byType(SplashOverlay));
      await clock.pump(tester, 20);
      expect(_exitOpacity(tester).value, lessThanOrEqualTo(mid));

      await clock.pump(tester, 600);
      expect(clock.completions, hasLength(1));
      expect(clock.elapsedMs, lessThan(1200));
    });
  });
}
