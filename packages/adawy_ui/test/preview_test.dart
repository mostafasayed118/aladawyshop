import 'package:adawy_ui/adawy_ui.dart';
import 'package:device_preview/device_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// adawyPreview gate: absent define + no [enabled] → pass-through;
/// [enabled: true] → wraps in DevicePreview.
void main() {
  Widget app(String tag) => MaterialApp(
        home: Scaffold(body: Center(child: Text(tag))),
      );

  testWidgets('enabled: false returns the app untouched (no DevicePreview)',
      (tester) async {
    await tester.pumpWidget(adawyPreview(app: app('bare'), enabled: false));
    expect(find.text('bare'), findsOneWidget);
    expect(find.byType(DevicePreview), findsNothing);
  });

  testWidgets('enabled: true wraps the app in DevicePreview', (tester) async {
    await tester.pumpWidget(adawyPreview(app: app('framed'), enabled: true));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(DevicePreview), findsOneWidget);
    expect(find.text('framed'), findsOneWidget);
  });
}
