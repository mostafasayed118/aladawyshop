import 'package:adawy_core/adawy_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// SENTRY-S1  additive unit tests for the DSN-gated Sentry bootstrap
/// (`adawyRunWithSentry`). Plain `test()` ONLY (the binding-slot lesson:
/// `testWidgets` boots its binding first and holds the slot, so the helper's
/// `SentryWidgetsFlutterBinding.ensureInitialized()` must run in plain
/// `test()` where no other binding is installed).
///
/// The real [SentryFlutter.init] touches platform channels and is NEVER run
/// here  every test injects a fake through the helper's `initHook` seam and,
/// for the dsn-present case, replays the captured options callback against a
/// locally constructed [SentryFlutterOptions] (constructor verified
/// channel-free in sentry_flutter 10.0.0: pure flag sets).
void main() {
  // Syntactically valid, obviously fake  no secrets (house rule).
  const fakeDsn = 'https://fakeKey@o0.ingest.sentry.io/0';

  test(
    'empty dsn -> fail-closed: appRunner runs once, Sentry init NEVER called',
    () async {
      var appRuns = 0;
      await adawyRunWithSentry(
        dsn: '',
        appRunner: () async => appRuns++,
        initHook: (_, {appRunner}) async =>
            fail('Sentry init must never run with an empty dsn'),
      );
      expect(appRuns, 1);
    },
  );

  test(
    'DEVICE_PREVIEW on (test override) -> Sentry skipped even with a dsn',
    () async {
      var appRuns = 0;
      await adawyRunWithSentry(
        dsn: fakeDsn,
        appRunner: () async => appRuns++,
        devicePreviewOverride: true,
        initHook: (_, {appRunner}) async =>
            fail('the preview binding must own the boot; Sentry must not init'),
      );
      expect(appRuns, 1);
    },
  );

  test(
    'dsn present, preview off -> init exactly once, approved options pinned, appRunner AFTER init',
    () async {
      final calls = <String>[];
      void Function(SentryFlutterOptions)? captured;
      await adawyRunWithSentry(
        dsn: fakeDsn,
        appRunner: () async => calls.add('appRunner'),
        initHook: (configure, {appRunner}) async {
          calls.add('init');
          captured = configure;
          await appRunner!();
          calls.add('init-done');
        },
      );
      expect(captured, isNotNull, reason: 'the init hook ran');
      expect(calls, [
        'init',
        'appRunner',
        'init-done',
      ], reason: 'SDK ordering: init work completes BEFORE appRunner runs');

      final options = SentryFlutterOptions();
      captured!(options);
      expect(options.dsn, fakeDsn, reason: 'dsn passed through to the options');
      expect(options.sendDefaultPii, isFalse);
      expect(options.tracesSampleRate, 0.1);
      expect(options.replay.sessionSampleRate, 0.0);
      expect(options.replay.onErrorSampleRate, 1.0);
      expect(
        options.release,
        'dev',
        reason: 'no SENTRY_RELEASE define in this test run -> fallback',
      );
      expect(
        options.environment,
        'dev',
        reason: 'no ADAWY_ENV define + kDebugMode is true in flutter test',
      );
    },
  );

  test(
    'dsn present, preview off -> SentryWidgetsFlutterBinding installed (idempotent re-entry)',
    () async {
      await adawyRunWithSentry(
        dsn: fakeDsn,
        appRunner: () async {},
        initHook: (_, {appRunner}) async => await appRunner!(),
      );
      expect(
        WidgetsBinding.instance,
        isA<SentryWidgetsFlutterBinding>(),
        reason:
            'ensureInitialized() runs for real on the dsn-present path; '
            'a repeated call (the previous test already installed the binding) '
            'returns the existing binding idempotently',
      );
    },
  );
}
