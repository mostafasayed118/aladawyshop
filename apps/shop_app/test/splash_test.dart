import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/splash/presentation/splash_page.dart';

/// SHOP-SPLASH-TESTS  the dedicated splash gate: the cold-entry predicate,
/// the extracted wipe math (via the public [splashWipeRect] seam) and the
/// overlay's playback/skip/reduced-motion behaviour.
///
/// Harness discipline: ONLY `MaterialApp(home: Scaffold(body: SplashOverlay))`
/// is pumped  never the app shell/router. All pumps are bounded 20 ms steps
/// (a single big pump can hang the FakeAsync zone); pumpAndSettle is
/// forbidden anywhere near the controller.

/// Fake-clock harness: owns the stepped-pump loop and the completion log.
/// `elapsedMs` is the sum of bounded 20 ms pump steps; [completions] records
/// the elapsed (ms) at each onCompleted call.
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

void main() {
  group('UNIT splashForColdEntry', () {
    test("root route '/' shows the splash", () {
      expect(splashForColdEntry('/'), isTrue);
    });

    test("empty default route shows the splash (host reports '')", () {
      expect(splashForColdEntry(''), isTrue);
    });

    test("deep link '/login' skips the splash", () {
      expect(splashForColdEntry('/login'), isFalse);
    });

    test("deep link '/home/quotes/abc' skips the splash", () {
      expect(splashForColdEntry('/home/quotes/abc'), isFalse);
    });

    test("an external url 'https://x/y' skips the splash", () {
      expect(splashForColdEntry('https://x/y'), isFalse);
    });
  });

  group('UNIT splashWipeRect', () {
    const size = Size(200, 80);

    test('t=0 rtl: zero-width rect anchored at the RIGHT edge', () {
      expect(
        splashWipeRect(t: 0, rtl: true, size: size),
        Rect.fromLTRB(size.width, 0, size.width, size.height),
      );
    });

    test('t=0 ltr: zero-width rect anchored at the LEFT edge', () {
      expect(
        splashWipeRect(t: 0, rtl: false, size: size),
        Rect.fromLTRB(0, 0, 0, size.height),
      );
    });

    test('t=1: full size rect in both directions', () {
      expect(
        splashWipeRect(t: 1, rtl: true, size: size),
        Rect.fromLTRB(0, 0, size.width, size.height),
      );
      expect(
        splashWipeRect(t: 1, rtl: false, size: size),
        Rect.fromLTRB(0, 0, size.width, size.height),
      );
    });

    test('t=0.5: exact mid rects; width grows monotonically with t', () {
      expect(
        splashWipeRect(t: 0.5, rtl: true, size: size),
        Rect.fromLTRB(size.width / 2, 0, size.width, size.height),
      );
      expect(
        splashWipeRect(t: 0.5, rtl: false, size: size),
        Rect.fromLTRB(0, 0, size.width / 2, size.height),
      );
      double widthAt(double t) =>
          splashWipeRect(t: t, rtl: true, size: size).width;
      final w25 = widthAt(0.25);
      final w50 = widthAt(0.5);
      final w75 = widthAt(0.75);
      expect(w25, lessThan(w50));
      expect(w50, lessThan(w75));
    });

    test('rtl=false mirrors rtl=true', () {
      const t = 0.3;
      final rtl = splashWipeRect(t: t, rtl: true, size: size);
      final ltr = splashWipeRect(t: t, rtl: false, size: size);
      expect(ltr.left, 0);
      expect(rtl.right, size.width);
      expect(ltr.right, moreOrLessEquals(size.width * t));
      expect(rtl.left, moreOrLessEquals(size.width * (1 - t)));
      expect(rtl.width, moreOrLessEquals(ltr.width));
      expect(rtl.top, ltr.top);
      expect(rtl.bottom, ltr.bottom);
    });
  });

  group('WIDGET SplashOverlay playback', () {
    testWidgets(
      'first frames: all three keys present, mark clipped-invisible',
      (tester) async {
        final clock = _Clock();
        await tester.pumpWidget(clock.harness());
        await clock.pump(tester, 60);

        expect(find.byKey(splashMarkKey), findsOneWidget);
        expect(find.byKey(splashWordmarkKey), findsOneWidget);
        expect(find.byKey(splashRuleKey), findsOneWidget);

        // The mark IS in the tree but its wipe clip is still zero-width at this
        // point (the wipe interval opens at 200 ms)  clipped-invisible.
        final clip = tester.renderObject<RenderClipRect>(
          find.descendant(
            of: find.byKey(splashMarkKey),
            matching: find.byType(ClipRect),
          ),
        );
        expect(
          clip.clipper!.getClip(clip.size),
          Rect.fromLTRB(0, 0, 0, clip.size.height),
        );
      },
    );

    testWidgets('full playback: onCompleted fires exactly once by ~2.2s', (
      tester,
    ) async {
      final clock = _Clock();
      await tester.pumpWidget(clock.harness());
      await clock.pump(tester, 2200);

      expect(clock.completions, hasLength(1));
      expect(clock.completions.single, greaterThanOrEqualTo(1800));
      expect(clock.completions.single, lessThanOrEqualTo(2200));
    });

    testWidgets('tap-to-skip completes well before the full duration', (
      tester,
    ) async {
      final clock = _Clock();
      await tester.pumpWidget(clock.harness());
      await clock.pump(tester, 300);
      expect(clock.completions, isEmpty);

      await tester.tap(find.byType(SplashOverlay));
      await clock.pump(tester, 300);

      expect(clock.completions, hasLength(1));
      expect(clock.elapsedMs, lessThan(1200));
    });

    testWidgets('reduced motion: static lockup immediately, done by ~600ms', (
      tester,
    ) async {
      final clock = _Clock();
      await tester.pumpWidget(clock.reducedHarness());
      await clock.pump(tester, 40);

      // Static lockup: no wipe, no scale  present and settled immediately.
      expect(find.byKey(splashMarkKey), findsOneWidget);
      expect(find.byKey(splashWordmarkKey), findsOneWidget);
      expect(find.byKey(splashRuleKey), findsOneWidget);

      await clock.pump(tester, 600);

      expect(clock.completions, hasLength(1));
      expect(clock.completions.single, lessThanOrEqualTo(640));
    });
  });
}
