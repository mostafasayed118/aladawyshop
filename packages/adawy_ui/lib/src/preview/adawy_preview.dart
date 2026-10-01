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
/// device_preview 3.0.0 replaced the wrapping widget with a binding:
/// `DevicePreview` now IS the app binding (a full WidgetsFlutterBinding
/// replacement) and must be installed BEFORE `runApp` boots. The argument
/// expression here is evaluated before `runApp` executes, so the ON branch
/// installs the preview binding at the last legal moment; `runApp` then
/// reuses it and the binding itself wraps the root via its
/// `wrapWithDefaultView` override (`DevicePreviewFrame` + background) —
/// there is no widget wrapper anymore. When the app booted through
/// [adawyPreviewBinding] (define on), this call resolves to the
/// already-installed binding — idempotent by design.
///
/// The preview is ON only when [enabled] is true or — usually — when the app
/// runs with `--dart-define=DEVICE_PREVIEW=true` (dev flavors; never prod).
/// Without it this returns [app] untouched, so release/AOT builds carry no
/// preview code path. The explicit [enabled] parameter exists for tests
/// (compile-time consts cannot change at runtime); the ON path must run
/// where no other binding is installed — plain `test()`, never `testWidgets`
/// (the test binding boots first and holds the binding slot).
Widget adawyPreview({required Widget app, bool? enabled}) {
  final on = enabled ?? _kDevicePreview;
  if (!on) return app;
  DevicePreview.enable(enabled: true);
  return app;
}

/// Boot-time binding initializer for every Adawy app — call in `main()` in
/// place of `WidgetsFlutterBinding.ensureInitialized()`, BEFORE `runApp`:
///
/// ```dart
/// void main() {
///   adawyPreviewBinding();
///   runApp(adawyPreview(app: const ShopApp()));
/// }
/// ```
///
/// The simulation is a binding, so with the define on it must own the
/// single binding slot from the start: a plain ensureInitialized first
/// would trip the SDK's double-init assert
/// (`Binding is already initialized to ...`, TASK DP-MIGRATE probe).
/// Define off (default; release-safe) this is exactly the plain boot —
/// zero preview machinery. The later [adawyPreview] ON branch then
/// resolves to the installed binding (idempotent).
///
/// TASK DP-GRANT (PM, shop main.dart:11): this helper carries the only
/// two binding calls a boot may make — `DevicePreview.enable(enabled:)`
/// when the define is on, `WidgetsFlutterBinding.ensureInitialized()`
/// otherwise. Nothing else binds here.
void adawyPreviewBinding() {
  if (_kDevicePreview) {
    DevicePreview.enable(enabled: true);
  } else {
    WidgetsFlutterBinding.ensureInitialized();
  }
}
