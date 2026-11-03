import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Compile-time gates (DEVICE_PREVIEW mirrors adawy_ui's read).
const _kDevicePreview = bool.fromEnvironment('DEVICE_PREVIEW');
const _kSentryRelease = String.fromEnvironment('SENTRY_RELEASE');
const _kAdawyEnv = String.fromEnvironment('ADAWY_ENV');

/// DSN-gated Sentry bootstrap  fail-closed: an empty [dsn] never touches
/// Sentry; the boot path is then exactly the plain one (same spirit as the
/// DEVICE_PREVIEW flag-off path in adawy_ui).
///
/// With a DSN the [SentryWidgetsFlutterBinding] is installed first  proven
/// idempotent with the later plain `WidgetsFlutterBinding.ensureInitialized()`
/// inside `adawyPreviewBinding()` (second call returns the existing binding;
/// the SDK only asserts on a SECOND CONSTRUCTION, foundation/binding.dart:165).
/// When DEVICE_PREVIEW is on (dev-only) Sentry is skipped entirely: the
/// preview binding must own the single binding slot.
///
/// Test-only seams (additive, house precedents: adawyPreview's `enabled`
/// param + scannerBuilder injection)  both default to the production
/// behavior when omitted, byte-equivalent:
/// - [devicePreviewOverride] forces the preview branch in tests (compile-time
///   consts cannot change at runtime).
/// - [initHook] replaces [SentryFlutter.init]  the real init touches
///   platform channels and cannot run in plain `test()`; the default
///   [_defaultSentryInit] forwards the exact same arguments to it.
typedef AdawySentryInitHook =
    Future<void> Function(
      void Function(SentryFlutterOptions) optionsConfiguration, {
      Future<void> Function()? appRunner,
    });

Future<void> _defaultSentryInit(
  void Function(SentryFlutterOptions) optionsConfiguration, {
  Future<void> Function()? appRunner,
}) => SentryFlutter.init(optionsConfiguration, appRunner: appRunner);

/// STARTUP-TRACE-SPLIT  Sentry-measured boot phase (owner decision, x4 apps).
///
/// The boot inside each main's `appRunner` is: binding -> windowManager
/// (desktop only) -> initDI() -> prewarmSplashBrand() (shop only) ->
/// onboarding-read -> runApp(). Each phase is wrapped with this helper so
/// its cost is visible per phase in Sentry (SDK-init vs initDI vs
/// prewarm/onboarding-read vs first-frame), inside the single `app.startup`
/// transaction started by [adawyRunWithSentry] below.
///
/// Fail-closed (sacred): when Sentry is disabled (empty DSN, preview path,
/// or init never ran) this just runs [runner]  byte-identical behavior,
/// zero overhead. Tracing errors never break boot (caught, span dropped).
Future<T> adawyTraceStartupPhase<T>(
  String phase,
  Future<T> Function() runner, {
  String operation = 'app.startup.phase',
}) async {
  if (!Sentry.isEnabled) return await runner();
  ISentrySpan? child;
  try {
    child = Sentry.getSpan()?.startChild(operation, description: phase);
  } catch (_) {
    child = null;
  }
  if (child == null) return await runner();
  try {
    return await runner();
  } finally {
    try {
      await child.finish();
    } catch (_) {
      // catch-by-design: observability must never throw into the host (SW-1 2026-10-16).
    }
  }
}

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
      options.environment = _kAdawyEnv.isEmpty
          ? (kDebugMode ? 'dev' : 'prod')
          : _kAdawyEnv;
    },
    // STARTUP-TRACE-SPLIT: one `app.startup` transaction per boot so the
    // per-phase spans from [adawyTraceStartupPhase] have a parent. Fail-closed:
    // with a disabled hub this is a NoOp span (tests) and boot is unchanged;
    // tracing errors never break boot. The empty-DSN / preview early-return
    // above is untouched (byte-identical, init never called).
    appRunner: () async {
      ISentrySpan? transaction;
      try {
        transaction = Sentry.startTransaction(
          'app.startup',
          'app.startup',
          description: 'App cold start',
          bindToScope: true,
        );
      } catch (_) {
        transaction = null;
      }
      try {
        await appRunner();
      } finally {
        if (transaction != null) {
          try {
            await transaction.finish();
          } catch (_) {
            // catch-by-design: observability must never throw into the host (SW-1 2026-10-16).
          }
        }
      }
    },
  );
}
