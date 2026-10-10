import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Compile-time gates (DEVICE_PREVIEW mirrors adawy_ui's read).
const _kDevicePreview = bool.fromEnvironment('DEVICE_PREVIEW');
const _kSentryRelease = String.fromEnvironment('SENTRY_RELEASE');
const _kAdawyEnv = String.fromEnvironment('ADAWY_ENV');

/// DSN-gated Sentry bootstrap — fail-closed: an empty [dsn] never touches
/// Sentry; the boot path is then exactly the plain one (same spirit as the
/// DEVICE_PREVIEW flag-off path in adawy_ui).
///
/// With a DSN the [SentryWidgetsFlutterBinding] is installed first — proven
/// idempotent with the later plain `WidgetsFlutterBinding.ensureInitialized()`
/// inside `adawyPreviewBinding()` (second call returns the existing binding;
/// the SDK only asserts on a SECOND CONSTRUCTION, foundation/binding.dart:165).
/// When DEVICE_PREVIEW is on (dev-only) Sentry is skipped entirely: the
/// preview binding must own the single binding slot.
///
/// Test-only seams (additive, house precedents: adawyPreview's `enabled`
/// param + scannerBuilder injection) — both default to the production
/// behavior when omitted, byte-equivalent:
/// - [devicePreviewOverride] forces the preview branch in tests (compile-time
///   consts cannot change at runtime).
/// - [initHook] replaces [SentryFlutter.init] — the real init touches
///   platform channels and cannot run in plain `test()`; the default
///   [_defaultSentryInit] forwards the exact same arguments to it.
typedef AdawySentryInitHook = Future<void> Function(
  void Function(SentryFlutterOptions) optionsConfiguration, {
  Future<void> Function()? appRunner,
});

Future<void> _defaultSentryInit(
  void Function(SentryFlutterOptions) optionsConfiguration, {
  Future<void> Function()? appRunner,
}) =>
    SentryFlutter.init(optionsConfiguration, appRunner: appRunner);

Future<void> adawyRunWithSentry({
  required String dsn,
  required Future<void> Function() appRunner,
  bool? devicePreviewOverride,
  AdawySentryInitHook? initHook,
}) async {
  if (dsn.isEmpty || (devicePreviewOverride ?? _kDevicePreview)) {
    await appRunner();
    return;
  }
  SentryWidgetsFlutterBinding.ensureInitialized();
  final init = initHook ?? _defaultSentryInit;
  await init(
    (options) {
      options.dsn = dsn;
      options.sendDefaultPii = false;
      options.tracesSampleRate = 0.1;
      options.replay.sessionSampleRate = 0;
      options.replay.onErrorSampleRate = 1.0;
      options.release = _kSentryRelease.isEmpty ? 'dev' : _kSentryRelease;
      options.environment =
          _kAdawyEnv.isEmpty ? (kDebugMode ? 'dev' : 'prod') : _kAdawyEnv;
    },
    appRunner: appRunner,
  );
}
