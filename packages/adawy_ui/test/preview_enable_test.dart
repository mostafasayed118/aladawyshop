import 'package:adawy_ui/adawy_ui.dart';
import 'package:device_preview/device_preview.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// adawyPreview ON path under device_preview 3.0.0: installs the
/// DevicePreview binding and returns the app object itself — the binding
/// wraps the root at runApp time (wrapWithDefaultView → DevicePreviewFrame),
/// so there is no widget to pump here.
///
/// Must stay a plain test(): testWidgets boots TestWidgetsFlutterBinding
/// first, and the SDK double-init assert would fire when adawyPreview tries
/// to install the preview binding (documented in adawy_preview.dart).
void main() {
  test(
    'enabled: true installs the DevicePreview binding, returns app as-is',
    () {
      const app = ColoredBox(color: Color(0xFF123456));
      final result = adawyPreview(app: app, enabled: true);
      expect(result, same(app));
      final binding = WidgetsBinding.instance;
      expect(binding, isA<DevicePreview>());
      expect((binding as DevicePreview).simulationEnabled, isTrue);
    },
  );
}
