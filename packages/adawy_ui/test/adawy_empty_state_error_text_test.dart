import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );

  testWidgets('errorText renders above the title in scheme.error', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const AdawyEmptyState(
          title: 'Nothing here yet',
          errorText: 'Load failed',
        ),
      ),
    );
    final errorFinder = find.text('Load failed');
    final titleFinder = find.text('Nothing here yet');
    expect(errorFinder, findsOneWidget);
    expect(titleFinder, findsOneWidget);
    expect(
      tester.getTopLeft(errorFinder).dy,
      lessThan(tester.getTopLeft(titleFinder).dy),
    );
    final scheme = Theme.of(
      tester.element(find.byType(AdawyEmptyState)),
    ).colorScheme;
    final errorText = tester.widget<Text>(errorFinder);
    expect(errorText.style?.color, scheme.error);
  });

  testWidgets('absent when errorText is null', (tester) async {
    await tester.pumpWidget(
      host(const AdawyEmptyState(title: 'Nothing here yet')),
    );
    expect(find.text('Load failed'), findsNothing);
    expect(find.text('Nothing here yet'), findsOneWidget);
    expect(find.byType(AdawyEmptyState), findsOneWidget);
  });
}
