import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'injection.dart';

Future<void> main() async {
  adawyPreviewBinding(); // define on → DevicePreview binding; else plain boot
  await initDI();
  runApp(
    // Device frames behind the DEVICE_PREVIEW dart-define (adawy_ui gate):
    // flutter run --dart-define=DEVICE_PREVIEW=true — off by default,
    // release-safe pass-through.
    adawyPreview(app: const PrintApp()),
  );
}
