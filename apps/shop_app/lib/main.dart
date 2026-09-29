import 'dart:io' show Platform;

import 'package:device_preview/device_preview.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'injection.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // window_manager is desktop-only: on Android/iOS its method channel has no
  // implementation (MissingPluginException) — the OS owns the window there.
  if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
    await windowManager.ensureInitialized();
    const options = WindowOptions(
      size: Size(1280, 800),
      minimumSize: Size(960, 640),
      center: true,
    );
    await windowManager.waitUntilReadyToShow(options, () async {
      await windowManager.show();
      await windowManager.focus();
    });
  }
  await initDI();
  runApp(
    // Debug-only device frames; enabled: kDebugMode makes the wrapper a
    // pass-through in release builds (no panels, no overlay).
    DevicePreview(
      enabled: kDebugMode,
      builder: (_) => const ShopApp(),
    ),
  );
}
