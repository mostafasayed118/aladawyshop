import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Kit coverage for the shared submit-success body (PRINT-BACKEND-SEAM) —
/// the pack/print fork ended here. Mirrors pack_app's
/// submit_success_view_test.dart (kept green through the pack shim).
void main() {
  var primaryTaps = 0;
  var secondaryTaps = 0;

  Future<void> pumpView(WidgetTester tester) async {
    primaryTaps = 0;
    secondaryTaps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SubmitSuccessView(
            icon: Icons.check_circle_rounded,
            title: 'Sent!',
            body: 'We received it',
            refLabel: 'Reference',
            reference: 'PT-2026-10001',
            primaryLabel: 'Another one',
            onPrimary: () => primaryTaps++,
            secondaryLabel: 'Go home',
            onSecondary: () => secondaryTaps++,
          ),
        ),
      ),
    );
  }

  testWidgets('SubmitSuccessView renders icon, copy and reference card', (
    tester,
  ) async {
    await pumpView(tester);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    expect(find.text('Sent!'), findsOneWidget);
    expect(find.text('We received it'), findsOneWidget);
    expect(find.text('Reference'), findsOneWidget);
    expect(find.text('PT-2026-10001'), findsOneWidget);
    expect(find.text('Another one'), findsOneWidget);
    expect(find.text('Go home'), findsOneWidget);
  });

  testWidgets('SubmitSuccessView wires both actions', (tester) async {
    await pumpView(tester);
    expect(primaryTaps, 0);
    expect(secondaryTaps, 0);
    await tester.tap(find.byType(FilledButton));
    await tester.tap(find.byType(TextButton));
    await tester.pump();
    expect(primaryTaps, 1);
    expect(secondaryTaps, 1);
  });
}
