import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );

  testWidgets('renders exactly one CircularProgressIndicator per indicator', (
    tester,
  ) async {
    await tester.pumpWidget(host(const AdawyBusyIndicator(size: 14)));
    expect(find.byType(AdawyBusyIndicator), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpWidget(
      host(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AdawyBusyIndicator(size: 14),
            AdawyBusyIndicator(size: 18),
          ],
        ),
      ),
    );
    expect(find.byType(AdawyBusyIndicator), findsNWidgets(2));
    expect(find.byType(CircularProgressIndicator), findsNWidgets(2));
  });

  testWidgets('size passes through to the rendered square box', (tester) async {
    await tester.pumpWidget(host(const AdawyBusyIndicator(size: 18)));
    expect(tester.getSize(find.byType(AdawyBusyIndicator)), const Size(18, 18));
  });

  testWidgets('strokeWidth defaults to 2; overrides and color pass through', (
    tester,
  ) async {
    await tester.pumpWidget(host(const AdawyBusyIndicator(size: 20)));
    var cpi = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(cpi.strokeWidth, 2);
    expect(cpi.color, isNull);

    await tester.pumpWidget(
      host(
        const AdawyBusyIndicator(
          size: 20,
          strokeWidth: 3,
          color: Color(0xFFCC0000),
        ),
      ),
    );
    cpi = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(cpi.strokeWidth, 3);
    expect(cpi.color, const Color(0xFFCC0000));
  });
}
