import 'package:pack_app/shared/widgets/admin_detail_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('AdminDetailRow renders label + value', (tester) async {
    await tester.pumpWidget(
      host(const AdminDetailRow(label: 'Email', value: 'a@b.com')),
    );
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('a@b.com'), findsOneWidget);
  });

  testWidgets('AdminDetailRow renders nothing for null or empty value', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const Column(
          children: [
            AdminDetailRow(label: 'L1', value: null),
            AdminDetailRow(label: 'L2', value: ''),
          ],
        ),
      ),
    );
    expect(find.text('L1'), findsNothing);
    expect(find.text('L2'), findsNothing);
  });
}
