import 'dart:io' show Platform;

import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'injection.dart';

Future<void> main() async {
  adawyPreviewBinding(); // define on → DevicePreview binding; else plain boot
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
    // Device frames behind the DEVICE_PREVIEW dart-define (adawy_ui gate):
    // flutter run --dart-define=DEVICE_PREVIEW=true — off by default,
    // release-safe pass-through.
    adawyPreview(app: const ShopApp()),
  );
}
