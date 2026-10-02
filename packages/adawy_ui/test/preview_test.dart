import 'package:adawy_ui/adawy_ui.dart';
import 'package:device_preview/device_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// adawyPreview gate: absent define + no [enabled] → pass-through (no
/// preview machinery in the tree). The ON path installs the DevicePreview
/// binding instead of wrapping a widget — covered in
/// preview_enable_test.dart (it must run where no test binding holds the
/// binding slot).
void main() {
  Widget app(String tag) => MaterialApp(
    home: Scaffold(body: Center(child: Text(tag))),
  );

  testWidgets(
    'enabled: false returns the app untouched (no preview machinery)',
    (tester) async {
      await tester.pumpWidget(adawyPreview(app: app('bare'), enabled: false));
      expect(find.text('bare'), findsOneWidget);
      expect(find.byType(DevicePreviewFrame), findsNothing);
    },
  );

  testWidgets('absent define (test default) is a pass-through', (tester) async {
    await tester.pumpWidget(adawyPreview(app: app('plain')));
    expect(find.text('plain'), findsOneWidget);
    expect(find.byType(DevicePreviewFrame), findsNothing);
  });
}
