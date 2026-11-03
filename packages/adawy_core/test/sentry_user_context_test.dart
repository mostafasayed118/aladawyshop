import 'dart:convert';

import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// SENTRY-S2a  additive tests for the PII-free Sentry user context
/// (`sentry_user_context.dart`). Plain `test()` ONLY (the binding-slot
/// lesson: no `testWidgets`, no binding, no flutter channels).
///
/// `Sentry.init` here is the DART-CORE init: `SentryFlutter` re-exports
/// `package:sentry/sentry.dart` (sentry_flutter.dart:5), so `Sentry` IS the
/// pure-Dart class  its static `init` builds a `Hub(options)` with no
/// flutter channels (verified against the pinned sentry 10.0.0 source:
/// sentry.dart:57-98, only dart:io's `IsolateErrorIntegration` runs, and
/// `close()` resets the hub to `NoOpHub`  sentry.dart:297-301).
///
/// FILE ORDER CONTRACT: the enabled-path test runs FIRST and closes the hub
/// in `finally`; the disabled-safety tests run AFTER it and pin
/// `Sentry.isEnabled == false` as a precondition, so a leaked hub would fail
/// loudly instead of silently testing the wrong path.
void main() {
  // Syntactically valid, obviously fake  no secrets (house rule).
  const fakeDsn = 'https://fakeKey@o0.ingest.sentry.io/0';

  String seg(Object json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');

  String buildJwt(Object payload) =>
      '${seg(const {'alg': 'HS256', 'typ': 'JWT'})}.${seg(payload)}.c2ln';

  test(
    'enabled: setAdawySentryUser pins id + company_id, NEVER email/username/ipAddress; empty userId clears',
    () async {
      try {
        await Sentry.init((options) {
          options.dsn = fakeDsn;
          options.debug = false;
        });
        expect(
          Sentry.isEnabled,
          isTrue,
          reason: 'precondition: the dart-core hub is live',
        );

        SentryUser? user;
        setAdawySentryUser(userId: 'u-1', companyId: 'supplies');
        await Sentry.configureScope((scope) {
          user = scope.user;
        });
        expect(user, isNotNull, reason: 'the user was set on the live hub');
        expect(user!.id, 'u-1');
        expect(user!.data?['company_id'], 'supplies');
        expect(user!.email, isNull, reason: 'PII law: no email');
        expect(user!.username, isNull, reason: 'PII law: no username');
        expect(user!.ipAddress, isNull, reason: 'PII law: no ipAddress');

        setAdawySentryUser(userId: '');
        await Sentry.configureScope((scope) {
          user = scope.user;
        });
        expect(user, isNull, reason: 'an empty userId clears the user');
      } finally {
        if (Sentry.isEnabled) await Sentry.close();
      }
      expect(
        Sentry.isEnabled,
        isFalse,
        reason: 'the hub must be restored to NoOp before the rest of the file',
      );
    },
  );

  test('disabled: set (with + without userId) and clear are safe no-ops', () {
    expect(
      Sentry.isEnabled,
      isFalse,
      reason: 'ordering pin: the enabled test above closed its hub',
    );
    expect(
      () => setAdawySentryUser(userId: 'u-1', companyId: 'supplies'),
      returnsNormally,
    );
    expect(() => setAdawySentryUser(), returnsNormally);
    expect(() => setAdawySentryUser(userId: ''), returnsNormally);
    expect(
      () => setAdawySentryUser(userId: null, companyId: 'supplies'),
      returnsNormally,
    );
    expect(() => clearAdawySentryUser(), returnsNormally);
  });

  test('adawyUidFromAccessToken: valid hand-built JWT sub decodes', () {
    expect(adawyUidFromAccessToken(buildJwt({'sub': 'user-123'})), 'user-123');
  });

  test('adawyUidFromAccessToken: demo token never decodes', () {
    expect(adawyUidFromAccessToken('demo_jwt_xxx'), isNull);
  });

  test('adawyUidFromAccessToken: malformed inputs are null, never throw', () {
    // Grouped per brief: null, empty, one part, non-base64 payload,
    // valid payload without sub, non-string sub, empty-string sub.
    const noSubPayload = {'exp': 9999999999};
    final cases = <String?, String?>{
      null: null,
      '': null,
      'onlyonepart': null,
      'a.!!!not-base64!!!.c': null,
      buildJwt(noSubPayload): null,
      buildJwt({'sub': 123}): null,
      buildJwt({'sub': ''}): null,
    };
    cases.forEach((token, expected) {
      expect(adawyUidFromAccessToken(token), expected, reason: 'token: $token');
    });
  });
}
