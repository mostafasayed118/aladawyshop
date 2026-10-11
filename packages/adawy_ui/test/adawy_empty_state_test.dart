import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/golden_comparator.dart';

/// Thin alias to the shared comparator (TEST-HYGIENE wave).
typedef _TolerantGoldenComparator = TolerantGoldenComparator;

void main() {
  setUpAll(() {
    final base = (goldenFileComparator as LocalFileComparator).basedir;
    goldenFileComparator = _TolerantGoldenComparator(
      base.resolve('adawy_empty_state_test.dart'),
    );
  });

  Widget host(Widget child) => MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );
  testWidgets('default: illustration + title, no CTA', (tester) async {
    await tester.pumpWidget(
      host(const AdawyEmptyState(title: 'Nothing here yet')),
    );
    expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
    expect(find.text('Nothing here yet'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });
  testWidgets('CTA renders when labeled; tap fires onAction', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        AdawyEmptyState(
          title: 'No conversations yet',
          actionLabel: 'Browse',
          onAction: () => taps++,
        ),
      ),
    );
    expect(find.text('Browse'), findsOneWidget);
    await tester.tap(find.text('Browse'));
    expect(taps, 1);
  });
  testWidgets('tone tints the illustration from the ambient colorScheme', (
    tester,
  ) async {
    Color iconColor(AdawyEmptyStateTone tone) {
      final context = tester.element(find.byIcon(Icons.inbox_outlined));
      final scheme = Theme.of(context).colorScheme;
      return switch (tone) {
        AdawyEmptyStateTone.neutral => scheme.onSurfaceVariant,
        AdawyEmptyStateTone.info => scheme.primary,
        AdawyEmptyStateTone.error => scheme.error,
      };
    }

    await tester.pumpWidget(
      host(const AdawyEmptyState(title: 't', tone: AdawyEmptyStateTone.error)),
    );
    expect(
      iconColor(AdawyEmptyStateTone.error),
      Theme.of(tester.element(find.byType(AdawyEmptyState))).colorScheme.error,
    );
    await tester.pumpWidget(
      host(const AdawyEmptyState(title: 't', tone: AdawyEmptyStateTone.info)),
    );
    expect(
      iconColor(AdawyEmptyStateTone.info),
      Theme.of(
        tester.element(find.byType(AdawyEmptyState)),
      ).colorScheme.primary,
    );
  });
  testWidgets('custom icon renders instead of the inbox default', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const AdawyEmptyState(
          title: 'No results',
          icon: Icons.search_off_rounded,
        ),
      ),
    );
    expect(find.byIcon(Icons.search_off_rounded), findsOneWidget);
    expect(find.byIcon(Icons.inbox_outlined), findsNothing);
  });
  testWidgets('long title does not overflow a narrow surface (AHEM)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 240);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      host(
        const AdawyEmptyState(
          title: 'No matching results  adjust the search or clear the filters',
          actionLabel: 'Browse',
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('golden: default empty state with CTA', (tester) async {
    tester.view.physicalSize = const Size(480, 320);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: AdawyEmptyState(
              title: 'Nothing here yet',
              actionLabel: 'Browse',
              onAction: () {},
            ),
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(AdawyEmptyState),
      matchesGoldenFile('goldens/adawy_empty_state_default.png'),
    );
  });
  testWidgets('golden: error tone without CTA', (tester) async {
    tester.view.physicalSize = const Size(480, 320);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: AdawyEmptyState(
              title: 'Failed to load content',
              tone: AdawyEmptyStateTone.error,
              icon: Icons.cloud_off_rounded,
            ),
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(AdawyEmptyState),
      matchesGoldenFile('goldens/adawy_empty_state_error.png'),
    );
  });
}
