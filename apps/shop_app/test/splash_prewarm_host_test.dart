import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/splash/presentation/splash_page.dart';
import 'package:shop_app/shared/theme/splash_prewarm_host.dart';

/// C5 (APP-FCM wave) — the extracted boot-overlay host, constructed DIRECTLY
/// (it used to be the file-private `_SplashPrewarmHost` in app.dart, which
/// the splash wave disclosed as uncoverable without an app.dart seam).
///
/// Pinned observable behavior, as implemented:
/// - a cold entry ('/' — the widget-test default route) mounts the splash
///   overlay ABOVE the child (the child builds beneath; the overlay's opaque
///   tap surface intercepts),
/// - the overlay unmounts ONLY when the pass completes (the host's
///   completion handoff), never before,
/// - after the handoff the child is the live tap target again.
///
/// Harness discipline (splash_test.dart house rules): ONLY
/// `MaterialApp(home: Scaffold(body: host))` is pumped — never the app
/// shell/router. All pumps are bounded 20 ms steps; pumpAndSettle is
/// forbidden anywhere near the controller.
void main() {
  const stepMs = 20;

  Future<int> pumpMs(WidgetTester tester, int ms) async {
    var elapsed = 0;
    while (elapsed < ms) {
      elapsed += stepMs;
      await tester.pump(const Duration(milliseconds: stepMs));
    }
    return elapsed;
  }

  /// Bounded drain: pumps in 20 ms steps until the overlay is gone (or the
  /// budget dies — the caller's find then fails loudly).
  Future<int> pumpUntilOverlayGone(WidgetTester tester, int budgetMs) async {
    var elapsed = 0;
    while (elapsed < budgetMs) {
      elapsed += stepMs;
      await tester.pump(const Duration(milliseconds: stepMs));
      if (find.byType(SplashOverlay).evaluate().isEmpty) break;
    }
    return elapsed;
  }

  Widget harness(ValueNotifier<int> childTaps) => MaterialApp(
    home: Scaffold(
      body: SplashPrewarmHost(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => childTaps.value++,
          child: const Text('BOOT-SURFACE'),
        ),
      ),
    ),
  );

  testWidgets(
    'cold boot: the overlay mounts above the child and intercepts its taps; '
    'completion unmounts the overlay and hands taps back',
    (t) async {
      final childTaps = ValueNotifier<int>(0);
      await t.pumpWidget(harness(childTaps));

      // Both mounted: the child builds BENEATH the playing overlay (the
      // pre-warm contract — the real home/login boots under the splash).
      expect(find.byType(SplashOverlay), findsOneWidget);
      expect(find.text('BOOT-SURFACE'), findsOneWidget);

      // The tap must land on the OVERLAY (opaque skip surface), never the
      // child: skipping is the observable proof of the Stack order. The tap
      // aims at the child's center but MISSES it by design (the overlay
      // intercepts) — warnIfMissed:false makes that intent explicit.
      await t.tap(find.text('BOOT-SURFACE'), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: stepMs));

      // The overlay survives while its exit tail plays — the host unmounts
      // it ONLY on completion, never on the tap itself.
      expect(find.byType(SplashOverlay), findsOneWidget);

      final elapsed = await pumpUntilOverlayGone(t, 600);
      expect(elapsed, lessThanOrEqualTo(600));
      expect(find.byType(SplashOverlay), findsNothing);
      expect(childTaps.value, 0);

      // The handoff: with the overlay gone the child is the live target.
      await t.tap(find.text('BOOT-SURFACE'));
      await t.pump(const Duration(milliseconds: stepMs));
      expect(childTaps.value, 1);
    },
  );

  testWidgets(
    'the overlay keeps playing untouched: no completion, no unmount '
    'within the pinned lead-in window',
    (t) async {
      final childTaps = ValueNotifier<int>(0);
      await t.pumpWidget(harness(childTaps));

      await pumpMs(t, 200);

      // No tap → the pass is still in its lead-in: the overlay is mounted,
      // the completion handoff has not fired.
      expect(find.byType(SplashOverlay), findsOneWidget);
      expect(find.text('BOOT-SURFACE'), findsOneWidget);
    },
  );
}
