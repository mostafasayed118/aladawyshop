import 'dart:async';
import 'dart:io' show Platform;

import 'package:adawy_core/adawy_core.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'fcm_token_transport.dart';

/// FCM device registration (2C-2)  makes THIS device KNOWN to the server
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
/// with alert+badge+sound, `provisional: false`  no silent-push posture;
/// the OS renders the dialog (no l10n keys  nothing in the app's widget
/// tree). A device whose permission is NOT `authorized` registers NOTHING:
/// 2C-3 would otherwise target a device that cannot display the message.
///
/// Token secrecy: tokens/JWTs are never logged  diagnostics are codes +
/// transport status text only (`FcmTokenTransportException` carries the
/// status/type, never the payload).
class FcmRegistrationService {
  final FcmTokenTransport transport;

  /// `ShopAuthUid.hasSupabaseSession`  the SAME tear-off injection style as
  /// the notifications stack (functions, never the storage object).
  final Future<bool> Function() hasSupabaseSession;

  /// `ShopAuthUid.memberJwt`  resolved fresh at every register (a refresh
  /// re-arms with the CURRENT session's JWT).
  final Future<String?> Function() resolveToken;

  /// Tenant identity from `CompanyConfig` (composition root, never here).
  final String companyId;

  /// This binary's app identity (`fcm_tokens.app` check-in constraint).
  static const app = 'shop';

  bool _active = false;
  bool _disposed = false;
  StreamSubscription<String>? _refreshSub;

  /// NOTIF N-FIX-4/5 test seam (the scannerBuilder house pattern): each
  /// Firebase step is injectable — tests pass controllable fakes so no
  /// Firebase channel is ever constructed there; the defaults are the REAL
  /// implementations. [isAndroid] mirrors the VersionGate precedent.
  final bool isAndroid;
  final Future<void> Function() initFirebase;
  final Future<AuthorizationStatus> Function() requestPermission;
  final Future<String?> Function() getFcmToken;
  final Stream<String> Function() tokenRefreshStream;

  FcmRegistrationService({
    required this.transport,
    required this.hasSupabaseSession,
    required this.resolveToken,
    required this.companyId,
    bool? isAndroid,
    Future<void> Function()? initFirebase,
    Future<AuthorizationStatus> Function()? requestPermission,
    Future<String?> Function()? getFcmToken,
    Stream<String> Function()? tokenRefreshStream,
  }) : isAndroid = isAndroid ?? Platform.isAndroid,
       initFirebase = initFirebase ?? _realInitFirebase,
       requestPermission = requestPermission ?? _realRequestPermission,
       getFcmToken = getFcmToken ?? _realGetToken,
       tokenRefreshStream = tokenRefreshStream ?? _realTokenRefreshStream;

  static Future<void> _realInitFirebase() => Firebase.initializeApp();

  static Future<AuthorizationStatus> _realRequestPermission() =>
      FirebaseMessaging.instance
          .requestPermission(
            alert: true,
            badge: true,
            sound: true,
            provisional: false,
          )
          .then((settings) => settings.authorizationStatus);

  static Future<String?> _realGetToken() =>
      FirebaseMessaging.instance.getToken();

  static Stream<String> _realTokenRefreshStream() =>
      FirebaseMessaging.instance.onTokenRefresh;

  /// The last token we registered (unregister needs it after sign-out) and
  /// the JWT that registered it  the sign-out path's storage is ALREADY
  /// cleared when we learn about it (AuthCubit.logout clears before
  /// emitting), so the captured JWT is the only auth the unregister RPC can
  /// ride; valid until its own expiry, silent no-op beyond.
  String? _registeredToken;
  String? _registeredJwt;

  /// Registers the device when a REAL session exists. Idempotent while
  /// active; every failure is best-effort (logged by code, never fatal).
  Future<void> start() async {
    if (_active || _disposed) return;
    // 2C-2 grant is Android-only (iOS deferred; desktop has no firebase
    // implementation  the guard also keeps a stray Windows call a no-op).
    if (!isAndroid) return;
    _active = true;
    try {
      await initFirebase();
      // N-FIX-5: stop() may tear the lifecycle down mid-flight — re-check
      // after EVERY await so a stale start() never re-registers a
      // signed-out device.
      if (_disposed || !_active) return;
      final status = await requestPermission();
      if (_disposed || !_active) return;
      if (status != AuthorizationStatus.authorized) {
        // N-FIX-4: release the lifecycle — the documented "retry on next
        // session acquire" needs start() re-enterable.
        _active = false;
        AdawyLog.info(
          'code=shop.fcm.permission_not_authorized '
          'status=${status.name}  device not registered',
          context: 'shop.fcm_registration',
        );
        return;
      }
      final token = await getFcmToken();
      if (_disposed || !_active) return;
      if (token == null || token.isEmpty) {
        _active = false;
        AdawyLog.warning(
          'code=shop.fcm.token_null  getToken returned empty; '
          'device not registered',
          context: 'shop.fcm_registration',
        );
        return;
      }
      if (_disposed || !_active) return;
      _refreshSub?.cancel();
      _refreshSub = tokenRefreshStream().listen(_onTokenRefresh);
      // N-FIX-TAIL: record the token the PLAIN path registered too — stop()
      // can only unregister what it knows about (the refresh path records
      // its token in _onTokenRefresh; this path had no setter, so the
      // initially-registered device row was never deleted on sign-out).
      // Exact guard semantics kept: set ONLY when _register actually
      // succeeded (every failure exit reports false).
      if (await _register(token)) {
        _registeredToken = token;
      }
    } catch (e) {
      _active = false;
      // Init/permission/token failures: the device simply stays unknown to
      // the server; the next session acquire retries (start is re-entered).
      AdawyLog.error(
        'code=shop.fcm.start_failed err=${e.runtimeType}  device not '
        'registered (retry on next session acquire)',
        context: 'shop.fcm_registration',
      );
    }
  }

  /// Sign-out / teardown: drop the refresh subscription, best-effort
  /// unregister (own-row delete rides the captured JWT  see the field doc)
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
        'code=shop.fcm.unregister_failed err=${e.runtimeType}  '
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

  /// Registers via the transport. Returns whether the registration actually
  /// SUCCEEDED (N-FIX-TAIL: the caller records [_registeredToken] only on
  /// true — every guard/failure exit below reports false; the refresh path
  /// keeps its own pre-set semantics).
  Future<bool> _register(String token) async {
    // N-FIX-5: a stop() racing this register must never re-register a
    // signed-out device — guard at the top AND after the token resolve.
    if (_disposed || !_active) return false;
    final jwt = await resolveToken();
    if (_disposed || !_active) return false;
    if (jwt == null || jwt.isEmpty) {
      // Session evaporated between the guard and here (logout race) —
      // registering would write an ownerless row; skip silently.
      AdawyLog.info(
        'code=shop.fcm.no_jwt_at_register  registration skipped',
        context: 'shop.fcm_registration',
      );
      return false;
    }
    _registeredJwt = jwt;
    // 2C-4 per-device tray-title language: device locale decides  any
    // 'ar*' system locale registers 'ar', everything else 'en'.
    final deviceLocale = Platform.localeName.toLowerCase().startsWith('ar')
        ? 'ar'
        : 'en';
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
      // N-FIX-4: release the lifecycle so the next session acquire (or a
      // token refresh) actually retries — start() early-returns while
      // _active is stuck true.
      _active = false;
      AdawyLog.warning(
        'code=shop.fcm.register_failed err=${e.runtimeType}  '
        'device stays unknown; the next session acquire or token refresh '
        'retries',
        context: 'shop.fcm_registration',
      );
      return false;
    }
    return true;
  }
}
