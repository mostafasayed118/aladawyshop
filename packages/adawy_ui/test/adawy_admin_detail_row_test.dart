import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('AdawyAdminDetailRow renders label + value', (tester) async {
    await tester.pumpWidget(
      host(const AdawyAdminDetailRow(label: 'Email', value: 'a@b.com')),
    );
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('a@b.com'), findsOneWidget);
  });

  testWidgets('AdawyAdminDetailRow renders nothing for null or empty value', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const Column(
          children: [
            AdawyAdminDetailRow(label: 'L1', value: null),
            AdawyAdminDetailRow(label: 'L2', value: ''),
          ],
        ),
      ),
    );
    expect(find.text('L1'), findsNothing);
    expect(find.text('L2'), findsNothing);
  });
}
