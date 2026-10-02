import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpGrid(
    WidgetTester tester,
    List<AdawyCountUpStat> stats,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdawyCountUpGrid(
            stats: stats,
            delegateBuilder: (constraints) =>
                const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.85,
                ),
          ),
        ),
      ),
    );
    // Let the post-frame reduced-motion pin (or the forward'd clock, then
    // 2s of frames) land on the FINAL values.
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
  }

  testWidgets('AdawyCountUpGrid renders final values for grouped + suffix', (
    tester,
  ) async {
    await pumpGrid(tester, const [
      AdawyCountUpStat(target: 12345, grouped: true, label: 'Capacity'),
      AdawyCountUpStat(target: 99, suffix: '+', label: 'Colors'),
    ]);
    expect(find.text('12,345'), findsOneWidget);
    expect(find.text('99+'), findsOneWidget);
    expect(find.text('Capacity'), findsOneWidget);
    expect(find.text('Colors'), findsOneWidget);
    expect(find.byType(AdawyCountUpGrid), findsOneWidget);
  });

  testWidgets('AdawyCountUpGrid staggers one tile per stat over one clock', (
    tester,
  ) async {
    await pumpGrid(tester, const [
      AdawyCountUpStat(target: 1, label: 'A'),
      AdawyCountUpStat(target: 2, label: 'B'),
      AdawyCountUpStat(target: 3, label: 'C'),
    ]);
    expect(find.byType(GlassCard), findsNWidgets(3));
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('AdawyCountUpGrid stat defaults: no grouping, no suffix', (
    tester,
  ) async {
    const stat = AdawyCountUpStat(target: 2026, label: 'Founded');
    expect(stat.grouped, isFalse);
    expect(stat.suffix, isEmpty);
    await pumpGrid(tester, [stat]);
    expect(find.text('2026'), findsOneWidget);
  });
}
