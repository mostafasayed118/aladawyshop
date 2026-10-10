import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'injection.dart';

Future<void> main() async {
  await adawyRunWithSentry(
    dsn: const String.fromEnvironment('SENTRY_DSN'),
    appRunner: () async {
      adawyPreviewBinding(); // define on → DevicePreview binding; else plain boot
      await initDI();
      runApp(
        // Device frames behind the DEVICE_PREVIEW dart-define (adawy_ui gate):
        // flutter run --dart-define=DEVICE_PREVIEW=true — off by default,
        // release-safe pass-through.
        adawyPreview(app: const GroupApp()),
      );
    },
  );
}
