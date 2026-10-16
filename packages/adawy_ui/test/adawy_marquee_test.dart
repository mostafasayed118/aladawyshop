import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// W3 kit tests: AdawyMarquee's two verbatim motion modes, the shared
/// gating (reduced motion / branch pin), and dispose cleanliness.
///
/// CLOCK DISCIPLINE: both drivers repeat FOREVER (class doc TEST-ZONE) —
/// `pumpAndSettle` is BANNED here too; bounded 20 ms pumps only, exactly
/// like both apps' suites.
void main() {
  Widget harness({
    required int itemCount,
    double? pxPerSecond,
    Duration? runDuration,
    bool disableAnimations = false,
    int? scopeBranch,
    int? branchIndex,
    ScrollController? pageScroll,
  }) {
    Widget marquee = AdawyMarquee(
      itemCount: itemCount,
      itemBuilder: (ctx, i) => SizedBox(width: 100, child: Text('t$i')),
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      separatorBuilder: (_) => const SizedBox(width: 10),
      pxPerSecond: pxPerSecond,
      runDuration: runDuration,
      pageScroll: pageScroll,
      branchIndex: branchIndex,
    );
    if (scopeBranch != null) {
      marquee = ActiveBranchScope(
        activeBranchIndex: scopeBranch,
        child: marquee,
      );
    }
    if (pageScroll != null) {
      // The real call sites own a page-level scrollable; the strip sits at
      // its top edge (= visible).
      marquee = ListView(
        controller: pageScroll,
        children: [
          SizedBox(height: 56, child: marquee),
          const SizedBox(height: 2000),
        ],
      );
    }
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(body: marquee),
      ),
    );
  }

  /// The strip's own (inner/last) ListView controller.
  ScrollController marqueeScroll(WidgetTester t) {
    final lists = t.widgetList<ListView>(find.byType(ListView)).toList();
    return lists.last.controller!;
  }

  /// Pump away and flush a frame so every test exits without a live ticker.
  Future<void> pumpAway(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 20));
  }

  testWidgets('renders two copies of every item', (t) async {
    await t.pumpWidget(harness(itemCount: 3, pxPerSecond: 28));
    expect(find.byType(AdawyMarquee), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      expect(find.text('t$i'), findsNWidgets(2));
    }
    await pumpAway(t);
  });

  testWidgets('mode A (pxPerSecond): advances across pumps and wraps at '
      'half the extent', (t) async {
    await t.pumpWidget(harness(itemCount: 6, pxPerSecond: 2800));
    final ctrl = marqueeScroll(t);
    await t.pump(const Duration(milliseconds: 20));
    await t.pump(const Duration(milliseconds: 20));
    expect(ctrl.offset, greaterThan(0), reason: 'driver must advance');

    final half = ctrl.position.maxScrollExtent / 2;
    expect(half, greaterThan(0), reason: 'probe needs a scrollable strip');
    // 18 more pumps = 18 × 56 px raw (1120 px ≫ half): every single tick
    // must stay inside the [0, half) loop window — that IS the wrap.
    for (var i = 0; i < 18; i++) {
      await t.pump(const Duration(milliseconds: 20));
      expect(ctrl.offset, greaterThanOrEqualTo(0));
      expect(ctrl.offset, lessThan(half));
    }
    await pumpAway(t);
  });

  testWidgets('mode B (runDuration): offset advances across pumps', (t) async {
    await t.pumpWidget(
      harness(itemCount: 6, runDuration: const Duration(seconds: 2)),
    );
    final ctrl = marqueeScroll(t);
    await t.pump(const Duration(milliseconds: 20));
    await t.pump(const Duration(milliseconds: 20));
    await t.pump(const Duration(milliseconds: 20));
    final early = ctrl.offset;
    expect(early, greaterThan(0), reason: 'fraction × copy must advance');
    await t.pump(const Duration(milliseconds: 20));
    await t.pump(const Duration(milliseconds: 20));
    expect(ctrl.offset, greaterThan(early));
    await pumpAway(t);
  });

  testWidgets('reduced motion (disableAnimations) keeps the strip static', (
    t,
  ) async {
    await t.pumpWidget(
      harness(itemCount: 6, pxPerSecond: 2800, disableAnimations: true),
    );
    final ctrl = marqueeScroll(t);
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
    expect(ctrl.offset, 0);
    await pumpAway(t);
  });

  testWidgets('branch pin: idles on a different branch, moves on match', (
    t,
  ) async {
    final pageScroll = ScrollController();
    await t.pumpWidget(
      harness(
        itemCount: 6,
        pxPerSecond: 2800,
        scopeBranch: 1,
        branchIndex: 0,
        pageScroll: pageScroll,
      ),
    );
    final ctrl = marqueeScroll(t);
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
    expect(ctrl.offset, 0, reason: 'active branch 1 ≠ pinned branch 0');

    await t.pumpWidget(
      harness(
        itemCount: 6,
        pxPerSecond: 2800,
        scopeBranch: 0,
        branchIndex: 0,
        pageScroll: pageScroll,
      ),
    );
    for (var i = 0; i < 3; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
    expect(
      ctrl.offset,
      greaterThan(0),
      reason: 'matching branch restarts the driver',
    );
    await pumpAway(t);
  });

  testWidgets('pump-away dispose leaves no errors and no live ticker', (
    t,
  ) async {
    await t.pumpWidget(harness(itemCount: 6, pxPerSecond: 2800));
    await t.pump(const Duration(milliseconds: 20));
    await t.pump(const Duration(milliseconds: 20));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 20));
    await t.pump(const Duration(milliseconds: 20));
    expect(t.takeException(), isNull);
  });
}
