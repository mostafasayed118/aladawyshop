import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('AdawySpecCard renders every row with a divider between them',
      (tester) async {
    await tester.pumpWidget(
      host(
        const AdawySpecCard(
          specs: {'Layers': '7', 'Material': 'Kraft', 'Closure': 'Tape'},
        ),
      ),
    );
    expect(find.text('Layers'), findsOneWidget);
    expect(find.text('Material'), findsOneWidget);
    expect(find.text('Closure'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('Kraft'), findsOneWidget);
    expect(find.text('Tape'), findsOneWidget);
    // n rows -> n-1 dividers.
    expect(find.byType(Divider), findsNWidgets(2));
  });

  testWidgets('AdawySpecCard with an empty map renders the bare card',
      (tester) async {
    await tester.pumpWidget(host(const AdawySpecCard(specs: {})));
    expect(find.byType(AdawySpecCard), findsOneWidget);
    expect(find.byType(Divider), findsNothing);
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('AdawySpecCard value run is LTR', (tester) async {
    await tester.pumpWidget(
      host(const AdawySpecCard(specs: {'Key': '12'})),
    );
    final value = tester.widget<Text>(find.text('12'));
    expect(value.textDirection, TextDirection.ltr);
  });

  testWidgets('AdawySpecCard long value does not overflow a narrow surface',
      (tester) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      host(
        // AHEM test-font metrics: every char renders fontSize-wide, so this
        // value (43 chars) overflows an unflexed Text on a 375px surface.
        const AdawySpecCard(
          specs: {'Code': 'XL-4071-REINFORCED-BAG-HANDLE-EXPORT-GRADE'},
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(
      find.text('XL-4071-REINFORCED-BAG-HANDLE-EXPORT-GRADE'),
      findsOneWidget,
    );
  });
}
