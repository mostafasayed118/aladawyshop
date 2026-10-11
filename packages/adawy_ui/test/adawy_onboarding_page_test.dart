import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// ONBOARDING-S2c — kit coverage for the shared cold-entry onboarding page.
///
/// Harness discipline (splash_test house law): bounded pump steps ONLY —
/// pumpAndSettle is forbidden near the flutter_animate effects. Every
/// flutter_animate mount creates a zero-duration timer (Animate._restart);
/// a pending one at teardown fails the test — so every widget-building pump
/// is followed by a positive-elapsed bounded flush (320 ms page animation +
/// 550 ms one-shot effect settle). Locale is pinned EN explicitly (chrome
/// labels 'Skip' / 'Next' / 'Get started').
void main() {
  const slides = [
    AdawyOnboardingSlide(title: 'T1', body: 'B1', icon: Icons.star_rounded),
    AdawyOnboardingSlide(title: 'T2', body: 'B2', icon: Icons.layers_rounded),
    AdawyOnboardingSlide(title: 'T3', body: 'B3', icon: Icons.check_rounded),
  ];

  var doneCount = 0;

  Future<void> pumpPage(
    WidgetTester tester, {
    bool reduced = false,
    bool rtl = false,
  }) async {
    doneCount = 0;
    Widget page = AdawyOnboardingPage(
      slides: slides,
      onDone: () => doneCount++,
    );
    if (rtl) {
      page = Directionality(textDirection: TextDirection.rtl, child: page);
    }
    await tester.pumpWidget(
      reduced
          // House reduced-motion pin (splash_test.dart pattern): outer
          // MediaQuery(disableAnimations: true) wraps the MaterialApp.
          ? MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: MaterialApp(locale: const Locale('en'), home: page),
            )
          : MaterialApp(locale: const Locale('en'), home: page),
    );
    // Flush the initial one-shot effects (max 550 ms: the icon scale).
    await tester.pump(const Duration(milliseconds: 550));
  }

  /// Advance one slide: start the 300 ms page animation, complete it, then
  /// flush the one-shot effects the rebuilt slide mounts ( onPageChanged
  /// rebuilds mid-animation; its zero-timers + delays need the 550 tail).
  Future<void> advance(WidgetTester tester) async {
    await tester.tap(find.byType(FilledButton));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 550));
  }

  ColorScheme schemeOf(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(AdawyOnboardingPage))).colorScheme;

  List<Color> dotColors(WidgetTester tester) =>
      tester
          .widgetList<AnimatedContainer>(
            find.descendant(
              of: find.byType(AdawyOnboardingPage),
              matching: find.byType(AnimatedContainer),
            ),
          )
          .map((c) => (c.decoration! as BoxDecoration).color!)
          .toList();

  testWidgets(
    'advances through slides; last CTA fires onDone exactly once',
    (tester) async {
      await pumpPage(tester);
      expect(find.text('T1'), findsOneWidget);
      expect(find.text('B1'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);

      await advance(tester);
      expect(find.text('T2'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);

      await advance(tester);
      expect(find.text('T3'), findsOneWidget);
      expect(find.text('Get started'), findsOneWidget);

      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(doneCount, 1);
      await tester.pump(const Duration(milliseconds: 100));
      expect(doneCount, 1);
    },
  );

  testWidgets('skip fires onDone exactly once from slide 1', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('Skip'));
    await tester.pump();
    expect(doneCount, 1);
  });

  testWidgets('dots: first active, second after advancing', (tester) async {
    await pumpPage(tester);
    final scheme = schemeOf(tester);
    expect(dotColors(tester), hasLength(3));
    expect(dotColors(tester)[0], scheme.secondary);
    expect(dotColors(tester)[1], scheme.outlineVariant);

    await advance(tester);
    expect(dotColors(tester)[0], scheme.outlineVariant);
    expect(dotColors(tester)[1], scheme.secondary);
  });

  testWidgets(
    'reduced motion: static render + advance jumps, onDone still fires',
    (tester) async {
      await pumpPage(tester, reduced: true);
      expect(find.text('T1'), findsOneWidget);
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('T2'), findsOneWidget);
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Get started'), findsOneWidget);
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(doneCount, 1);
    },
  );

  /// X-scale of the arrow's NEAREST Transform ancestor — the CTA's
  /// Transform.flip wraps the Icon directly, so this reads exactly the
  /// affordance flip (framework adds unrelated Transforms elsewhere, so a
  /// tree-wide predicate is ambiguous).
  double arrowXScale(WidgetTester tester) {
    var scale = 1.0;
    tester
        .element(find.byIcon(Icons.arrow_forward_rounded))
        .visitAncestorElements((el) {
          final w = el.widget;
          if (w is Transform) {
            scale = w.transform.storage[0];
            return false;
          }
          return true;
        });
    return scale;
  }

  testWidgets('direction-aware arrow: LTR identity, RTL x-flipped', (
    tester,
  ) async {
    await pumpPage(tester);
    expect(arrowXScale(tester), 1.0);
    await pumpPage(tester, rtl: true);
    expect(arrowXScale(tester), -1.0);
  });

  testWidgets(
    'wide surface caps the slide column at 480 and stays functional',
    (tester) async {
      tester.view.physicalSize = const Size(900, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await pumpPage(tester);
      expect(
        find.byWidgetPredicate(
          (w) => w is ConstrainedBox && w.constraints.maxWidth == 480,
        ),
        findsOneWidget,
      );
      expect(
        tester.getSize(find.byType(PageView)).width,
        lessThanOrEqualTo(480),
      );
      await advance(tester);
      expect(find.text('T2'), findsOneWidget);
    },
  );
}
