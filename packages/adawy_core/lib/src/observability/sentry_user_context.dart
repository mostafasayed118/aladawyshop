import 'dart:convert';

import 'package:sentry_flutter/sentry_flutter.dart';

/// SENTRY-S2a — PII-free Sentry user context (house PII law: the apps go
/// live with real PII, so NOTHING beyond the opaque identifiers below may
/// reach Sentry — never email/phone/name).
///
/// Enablement mirrors the dsn-gated bootstrap (sentry_bootstrap.dart):
/// `Sentry.isEnabled` is false until `adawyRunWithSentry` inits with a
/// non-empty DSN — before init the global hub is `NoOpHub()` (sentry 10.0.0
/// sentry.dart `static Hub _hub = NoOpHub()`; noop_hub.dart:72
/// `isEnabled => false`), so every helper here is a safe no-op when Sentry
/// was never enabled — including in flutter tests.

/// Sets the Sentry user to `{id: supabase user UUID, data: {company_id}}`.
/// A null/empty [userId] (or a disabled Sentry) clears the user instead —
/// [SentryUser] asserts at least one of id/username/email/ipAddress, and an
/// unresolvable id must never become PII by another route.
void setAdawySentryUser({String? userId, String? companyId}) {
  if (!Sentry.isEnabled) return;
  final id = (userId == null || userId.isEmpty) ? null : userId;
  if (id == null) {
    clearAdawySentryUser();
    return;
  }
  Sentry.configureScope(
    (scope) => scope.setUser(
      SentryUser(
        id: id,
        data: (companyId == null || companyId.isEmpty)
            ? null
            : <String, String>{'company_id': companyId},
      ),
    ),
  );
}

/// Back to anonymous (logout / dead session). No-op when Sentry is disabled.
void clearAdawySentryUser() {
  if (!Sentry.isEnabled) return;
  Sentry.configureScope((scope) => scope.setUser(null));
}

/// Decodes the auth uid (`sub`) from a Supabase access JWT — shared by the
/// admin consoles (pack/print) whose auth boundary exposes only the token.
/// Same offline decode shape as shop's ShopAuthUid.uid / group's
/// ChatIdentityDecoder. Null for null/empty/demo (`demo_jwt_…`)/malformed
/// tokens; never throws.
String? adawyUidFromAccessToken(String? token) {
  if (token == null || token.isEmpty) return null;
  try {
    final parts = token.split('.');
    if (parts.length < 2) return null;
    final payload =
        jsonDecode(
              utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
            )
            as Map;
    final sub = payload['sub'];
    return sub is String && sub.isNotEmpty ? sub : null;
  } catch (_) {
    return null;
  }
}
