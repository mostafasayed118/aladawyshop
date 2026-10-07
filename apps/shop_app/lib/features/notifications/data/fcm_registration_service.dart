import 'dart:async';
import 'dart:io' show Platform;

import 'package:adawy_core/adawy_core.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'fcm_token_transport.dart';

/// FCM device registration (2C-2) — makes THIS device KNOWN to the server
/// via the 2C-1 RPCs; NO message handling here (2C-3 owns sending/UI).
///
/// Lifecycle ownership mirrors `NotificationsRealtimeService`: [start] is
/// idempotent (a repeat start while active is a no-op), [stop] is
/// restart-safe, [dispose] is terminal.
///
/// The DI gate (the reason tests never touch a firebase channel): the ONLY
/// way a [FcmRegistrationService] instance exists is the boot trigger in
/// `app.dart`, which resolves it from `sl` ONLY after a real Supabase
/// session is confirmed (the `ShopAuthUid.hasSupabaseSession` tear-off —
/// false for the demo gate, and a storage read that THROWS inside flutter
/// tests is caught and treated as signed-out). Signed-out/demo/test → never
/// constructed → `Firebase.initializeApp` never runs there.
///
/// Final permission posture (2C-2 grant, disclosed): `requestPermission`
/// with alert+badge+sound, `provisional: false` — no silent-push posture;
/// the OS renders the dialog (no l10n keys — nothing in the app's widget
/// tree). A device whose permission is NOT `authorized` registers NOTHING:
/// 2C-3 would otherwise target a device that cannot display the message.
///
/// Token secrecy: tokens/JWTs are never logged — diagnostics are codes +
/// transport status text only (`FcmTokenTransportException` carries the
/// status/type, never the payload).
class FcmRegistrationService {
  final FcmTokenTransport transport;

  /// `ShopAuthUid.hasSupabaseSession` — the SAME tear-off injection style as
  /// the notifications stack (functions, never the storage object).
  final Future<bool> Function() hasSupabaseSession;

  /// `ShopAuthUid.memberJwt` — resolved fresh at every register (a refresh
  /// re-arms with the CURRENT session's JWT).
  final Future<String?> Function() resolveToken;

  /// Tenant identity from `CompanyConfig` (composition root, never here).
  final String companyId;

  /// This binary's app identity (`fcm_tokens.app` check-in constraint).
  static const app = 'shop';

  bool _active = false;
  bool _disposed = false;
  StreamSubscription<String>? _refreshSub;

  /// The last token we registered (unregister needs it after sign-out) and
  /// the JWT that registered it — the sign-out path's storage is ALREADY
  /// cleared when we learn about it (AuthCubit.logout clears before
  /// emitting), so the captured JWT is the only auth the unregister RPC can
  /// ride; valid until its own expiry, silent no-op beyond.
  String? _registeredToken;
  String? _registeredJwt;

  FcmRegistrationService({
    required this.transport,
    required this.hasSupabaseSession,
    required this.resolveToken,
    required this.companyId,
  });

  /// Registers the device when a REAL session exists. Idempotent while
  /// active; every failure is best-effort (logged by code, never fatal).
  Future<void> start() async {
    if (_active || _disposed) return;
    // 2C-2 grant is Android-only (iOS deferred; desktop has no firebase
    // implementation — the guard also keeps a stray Windows call a no-op).
    if (!Platform.isAndroid) return;
    _active = true;
    try {
      await Firebase.initializeApp();
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      if (settings.authorizationStatus != AuthorizationStatus.authorized) {
        AdawyLog.info(
          'code=shop.fcm.permission_not_authorized '
          'status=${settings.authorizationStatus.name} — device not registered',
          context: 'shop.fcm_registration',
        );
        return;
      }
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) {
        AdawyLog.warning(
          'code=shop.fcm.token_null — getToken returned empty; '
          'device not registered',
          context: 'shop.fcm_registration',
        );
        return;
      }
      _refreshSub?.cancel();
      _refreshSub = FirebaseMessaging.instance.onTokenRefresh.listen(
        _onTokenRefresh,
      );
      await _register(token);
    } catch (e) {
      // Init/permission/token failures: the device simply stays unknown to
      // the server; the next session acquire retries (start is re-entered).
      AdawyLog.error(
        'code=shop.fcm.start_failed err=${e.runtimeType} — device not '
        'registered (retry on next session acquire)',
        context: 'shop.fcm_registration',
      );
    }
  }

  /// Sign-out / teardown: drop the refresh subscription, best-effort
  /// unregister (own-row delete rides the captured JWT — see the field doc)
  /// and delete the local token. Restart-safe: [start] works again after.
  Future<void> stop() async {
    if (!_active || _disposed) return;
    _active = false;
    await _refreshSub?.cancel();
    _refreshSub = null;
    final token = _registeredToken;
    final jwt = _registeredJwt ?? await resolveToken();
    _registeredToken = null;
    _registeredJwt = null;
    if (token == null) return;
    try {
      if (jwt != null) {
        await transport.unregister(token: token, jwt: jwt);
      }
    } catch (e) {
      // A failed unregister leaves an orphan row that self-heals: the same
      // token re-registering on a later sign-in is the 2C-1 upsert (new
      // user_id). Logged by code only.
      AdawyLog.warning(
        'code=shop.fcm.unregister_failed err=${e.runtimeType} — '
        'row self-heals on the next register (token upsert)',
        context: 'shop.fcm_registration',
      );
    }
    try {
      await FirebaseMessaging.instance.deleteToken();
    } catch (e) {
      AdawyLog.warning(
        'code=shop.fcm.delete_token_failed err=${e.runtimeType}',
        context: 'shop.fcm_registration',
      );
    }
  }

  /// TERMINAL teardown: [stop] first. After this the service is dead.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await stop();
  }

  Future<void> _onTokenRefresh(String token) async {
    if (!_active || _disposed) return;
    _registeredToken = token;
    await _register(token);
  }

  Future<void> _register(String token) async {
    final jwt = await resolveToken();
    if (jwt == null || jwt.isEmpty) {
      // Session evaporated between the guard and here (logout race) —
      // registering would write an ownerless row; skip silently.
      AdawyLog.info(
        'code=shop.fcm.no_jwt_at_register — registration skipped',
        context: 'shop.fcm_registration',
      );
      return;
    }
    _registeredJwt = jwt;
    // 2C-4 per-device tray-title language: device locale decides — any
    // 'ar*' system locale registers 'ar', everything else 'en'.
    final deviceLocale =
        Platform.localeName.toLowerCase().startsWith('ar') ? 'ar' : 'en';
    try {
      await transport.register(
        token: token,
        jwt: jwt,
        companyId: companyId,
        platform: Platform.operatingSystem, // 'android' (the guard above)
        app: app,
        locale: deviceLocale,
      );
    } catch (e) {
      AdawyLog.warning(
        'code=shop.fcm.register_failed err=${e.runtimeType} — '
        'device stays unknown; the refresh stream retries',
        context: 'shop.fcm_registration',
      );
    }
  }
}
