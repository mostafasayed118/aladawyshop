import 'package:device_preview/device_preview.dart';
import 'package:flutter/widgets.dart';

/// Compile-time gate: `flutter run --dart-define=DEVICE_PREVIEW=true`.
/// Absent (or false) the wrapper is a pass-through — zero preview machinery,
/// release-safe.
const _kDevicePreview = bool.fromEnvironment('DEVICE_PREVIEW');

/// Central DevicePreview gate for every Adawy app — wrap the app root once:
///
/// ```dart
/// runApp(adawyPreview(app: const ShopApp()));
/// ```
///
/// The preview is ON only when [enabled] is true or — usually — when the app
/// runs with `--dart-define=DEVICE_PREVIEW=true` (dev flavors; never prod).
/// Without it this returns [app] untouched, so release/AOT builds carry no
/// preview code path. The explicit [enabled] parameter exists for tests
/// (compile-time consts cannot change at runtime).
Widget adawyPreview({required Widget app, bool? enabled}) {
  final on = enabled ?? _kDevicePreview;
  if (!on) return app;
  return DevicePreview(enabled: true, builder: (_) => app);
}
