import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/splash/presentation/splash_page.dart';

/// SPLASH-FIX WAVE  continuity-path coverage (C1, additive;
/// splash_test.dart frozen): the ANDROID lockup via the public
/// [SplashOverlay.debugForceContinuity] probe seam  both pins, since the
/// knob is a plain constructor param (existing tests leave it null = the
/// platform decides, false on this Windows host).
///
/// The continuity contract: the native launch screen's wordmark surface
/// holds (mark slot EMPTY  the wipe is skipped), the red underline still
/// draws, and the pass completes on the SHORT 950ms table (vs the 1800ms
/// full wipe). Bounded 20 ms pumps only.
class _Clock {
  final List<int> completions = <int>[];
  int elapsedMs = 0;

  Widget harness({bool? continuity}) => MaterialApp(
    home: Scaffold(
      body: SplashOverlay(
        onCompleted: () => completions.add(elapsedMs),
        debugForceContinuity: continuity,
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

void main() {
  group('CONTINUITY C1: debugForceContinuity = true (the Android path)', () {
    testWidgets('lockup box holds, mark absent, short 950ms pass', (
      tester,
    ) async {
      final clock = _Clock();
      await tester.pumpWidget(clock.harness(continuity: true));
      await clock.pump(tester, 60);

      // The native-geometry lockup box: 190x143 (mdpi = logical), the
      // wordmark inside it, the mark slot empty (wipe skipped by design).
      expect(find.byKey(splashLockupKey), findsOneWidget);
      expect(find.byKey(splashWordmarkKey), findsOneWidget);
      expect(find.byKey(splashRuleKey), findsOneWidget);
      expect(find.byKey(splashMarkKey), findsNothing);

      final box = tester.getRect(find.byKey(splashLockupKey));
      expect(box.width, closeTo(190, 0.5));
      expect(box.height, closeTo(143, 1.0));

      // The short table completes ~950ms (not the 1800ms wipe).
      await clock.pump(tester, 1100);
      expect(clock.completions, hasLength(1));
      expect(clock.completions.single, lessThanOrEqualTo(1200));
    });
  });

  group('CONTINUITY C1: debugForceContinuity = false (pinned full wipe)', () {
    testWidgets('mark present, no lockup box, full 1800ms pass', (
      tester,
    ) async {
      final clock = _Clock();
      await tester.pumpWidget(clock.harness(continuity: false));
      await clock.pump(tester, 60);

      expect(find.byKey(splashMarkKey), findsOneWidget);
      expect(find.byKey(splashWordmarkKey), findsOneWidget);
      expect(find.byKey(splashRuleKey), findsOneWidget);
      expect(find.byKey(splashLockupKey), findsNothing);

      await clock.pump(tester, 2200);
      expect(clock.completions, hasLength(1));
      expect(clock.completions.single, greaterThanOrEqualTo(1800));
      expect(clock.completions.single, lessThanOrEqualTo(2200));
    });
  });
}
