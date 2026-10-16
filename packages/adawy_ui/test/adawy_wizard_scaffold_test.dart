import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late TextTheme tt;
  late ColorScheme scheme;

  Widget host(Widget child) => MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) {
          tt = Theme.of(context).textTheme;
          scheme = Theme.of(context).colorScheme;
          return child;
        },
      ),
    ),
  );

  // Loose vertical constraints, so a sheet can shrink-wrap under its cap.
  Widget looseHost(Widget child) => MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.topCenter,
        child: Builder(
          builder: (context) {
            tt = Theme.of(context).textTheme;
            scheme = Theme.of(context).colorScheme;
            return child;
          },
        ),
      ),
    ),
  );

  testWidgets(
    'AdawySpecPanel renders the title in titleMedium above the child, '
    'with no leading gap when leading is empty',
    (tester) async {
      await tester.pumpWidget(
        host(const AdawySpecPanel(title: 'Spec', child: Text('Rows'))),
      );
      expect(tester.widget<Text>(find.text('Spec')).style, tt.titleMedium);
      expect(find.text('Rows'), findsOneWidget);
      // Empty leading: the title sits exactly at the 16px panel padding.
      expect(tester.getTopLeft(find.text('Spec')).dy, 16.0);
    },
  );

  testWidgets('AdawySpecPanel renders leading as-is and adds the 16px gap '
      'after it', (tester) async {
    await tester.pumpWidget(
      host(
        const AdawySpecPanel(
          title: 'Spec',
          leading: [Text('Preview')],
          child: Text('Rows'),
        ),
      ),
    );
    final previewBottom = tester.getBottomLeft(find.text('Preview')).dy;
    final titleTop = tester.getTopLeft(find.text('Spec')).dy;
    expect(titleTop - previewBottom, 16.0);
  });

  testWidgets('AdawySummaryRows renders each pair label-over-value with the '
      'exact styles, 12px apart', (tester) async {
    await tester.pumpWidget(
      host(
        const AdawySummaryRows(
          rows: [('Layers', '7'), ('Shape', 'Square')],
          emptyText: 'Empty',
        ),
      ),
    );
    expect(
      tester.widget<Text>(find.text('Layers')).style,
      tt.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
    );
    expect(tester.widget<Text>(find.text('7')).style, tt.bodyLarge);
    // Label sits directly above its value; 12px separate the pairs.
    final labelBottom = tester.getBottomLeft(find.text('Layers')).dy;
    final valueTop = tester.getTopLeft(find.text('7')).dy;
    expect(valueTop - labelBottom, 0.0);
    final valueBottom = tester.getBottomLeft(find.text('7')).dy;
    final nextLabelTop = tester.getTopLeft(find.text('Shape')).dy;
    expect(nextLabelTop - valueBottom, 12.0);
    final gaps = find.descendant(
      of: find.byType(AdawySummaryRows),
      matching: find.byType(SizedBox),
    );
    expect(gaps, findsNWidgets(2));
    for (final element in gaps.evaluate()) {
      expect(
        (element.widget as SizedBox).height,
        12.0,
      );
    }
  });

  testWidgets('AdawySummaryRows renders emptyText in onSurfaceVariant when '
      'there are no rows', (tester) async {
    await tester.pumpWidget(
      host(
        const AdawySummaryRows(rows: [], emptyText: 'Nothing picked yet'),
      ),
    );
    expect(tester.widget<Text>(find.text('Nothing picked yet')).style,
        tt.bodyMedium?.copyWith(color: scheme.onSurfaceVariant));
    expect(
      find.descendant(
        of: find.byType(AdawySummaryRows),
        matching: find.byType(Column),
      ),
      findsNothing,
    );
  });

  testWidgets('AdawySummarySheet renders the titleLarge heading above the '
      'child with 24px horizontal padding', (tester) async {
    await tester.pumpWidget(
      host(const AdawySummarySheet(title: 'Summary', child: Text('Body'))),
    );
    expect(tester.widget<Text>(find.text('Summary')).style, tt.titleLarge);
    expect(find.text('Body'), findsOneWidget);
    final titleRect = tester.getRect(find.text('Summary'));
    expect(titleRect.left, 24.0);
    expect(titleRect.top, 0.0);
    expect(
      tester.getTopLeft(find.text('Body')).dy - titleRect.bottom,
      16.0,
    );
  });

  testWidgets('AdawySummarySheet caps at 75% of the viewport height',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      looseHost(
        const AdawySummarySheet(
          title: 'Summary',
          child: SizedBox(height: 2000),
        ),
      ),
    );
    expect(tester.getSize(find.byType(AdawySummarySheet)).height, 600.0);

    await tester.pumpWidget(
      looseHost(const AdawySummarySheet(title: 'Summary', child: Text('B'))),
    );
    expect(
      tester.getSize(find.byType(AdawySummarySheet)).height,
      lessThan(600.0),
    );
  });
}
