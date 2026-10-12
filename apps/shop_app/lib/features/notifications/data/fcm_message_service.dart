import 'dart:async';
import 'dart:io' show Platform;

import 'package:adawy_core/adawy_core.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;

/// FCM message handling (2C-3, Option 1)  a tray-tap NAVIGATION service:
/// EVERY tap on a background/terminated push opens the notifications center
/// (`/notifications`), regardless of the message payload.
///
/// Option 1 contract (PM-verified design): the destination is ALWAYS the
/// center  the payload is never decoded here and the N-FIX-8 shape gate is
/// NOT applied (it lives in the center's own row tap and stays there). The
/// plugin already renders the message in the system tray (server per-locale
/// titles); this service only turns the tap into a destination event.
///
/// FOREGROUND STAYS SILENT: there is NO `onMessage` subscription. A
/// foreground delivery updates the badge + list through the realtime socket
/// (NotificationsRealtimeService)  nothing navigates, zero l10n keys.
///
/// The two tap sources:
/// - background  `onMessageOpenedApp` (app running, message tapped from the
///   tray)  every event emits immediately;
/// - terminated  `getInitialMessage` (cold start launched BY the tap)  the
///   event is gated behind the mount barrier so it fires only after the app
///   is mounted and routable (the R-FIX-2 endOfFrame precedent:
///   checkout_form.dart settles the route stack one endOfFrame before its
///   own push). A normal cold boot (no tap) resolves null and never emits.
///
/// Lifecycle ownership mirrors `FcmRegistrationService` exactly: [start] is
/// idempotent (a repeat start while active is a no-op), [stop] is
/// restart-safe, [dispose] is terminal.
///
/// DI gate + signed-out honesty: the ONLY way this service starts is the
/// app.dart session trigger, which resolves it from `sl` ONLY after a real
/// Supabase session is confirmed (the SAME `hasSupabaseSession` tear-off
/// gate as [FcmRegistrationService]). Signed out = the service never starts:
/// the tray tap still OPENS the app (the OS renders the message), but no
/// navigation event fires. A signed-in cold tap composes the push; the
/// router's auth gate rewrites a signed-out race to /login (accepted
/// fail-soft  no pending-tap persistence).
///
/// The step seam (the N-FIX-4/5 house pattern): each Firebase step is
/// injectable  tests pass controllable fakes so no Firebase channel is ever
/// constructed there; the defaults are the REAL implementations, invoked
/// lazily ONLY inside [start].
class FcmMessageService {
  bool _active = false;
  bool _disposed = false;
  StreamSubscription<RemoteMessage>? _openedSub;
  final _taps = StreamController<void>.broadcast();

  /// Every tray tap (background or terminated)  one event, no payload.
  /// Consumed by the app-side listener in app.dart, which pushes
  /// `/notifications`. Closed on [dispose] (terminal).
  Stream<void> get taps => _taps.stream;

  /// The same `isAndroid` guard as the registration service: 2C-2 granted
  /// Android only, so taps can only exist where registration exists.
  final bool isAndroid;
  final Future<void> Function() initFirebase;
  final Future<RemoteMessage?> Function() initialMessage;
  final Stream<RemoteMessage> Function() messageOpenedApp;

  /// The first-frame barrier the TERMINATED tap waits behind (R-FIX-2
  /// precedent). Injectable so pure tests can gate/observe the ordering
  /// without a widget pump; the default completes after the next rendered
  /// frame (mounted + routable).
  final Future<void> Function() mountBarrier;

  FcmMessageService({
    bool? isAndroid,
    Future<void> Function()? initFirebase,
    Future<RemoteMessage?> Function()? initialMessage,
    Stream<RemoteMessage> Function()? messageOpenedApp,
    Future<void> Function()? mountBarrier,
  }) : isAndroid = isAndroid ?? Platform.isAndroid,
       initFirebase = initFirebase ?? _realInitFirebase,
       initialMessage = initialMessage ?? _realInitialMessage,
       messageOpenedApp = messageOpenedApp ?? _realMessageOpenedApp,
       mountBarrier = mountBarrier ?? _realMountBarrier;

  static Future<void> _realInitFirebase() => Firebase.initializeApp();

  static Future<RemoteMessage?> _realInitialMessage() =>
      FirebaseMessaging.instance.getInitialMessage();

  static Stream<RemoteMessage> _realMessageOpenedApp() =>
      FirebaseMessaging.onMessageOpenedApp;

  static Future<void> _realMountBarrier() => WidgetsBinding.instance.endOfFrame;

  /// Subscribes the two tap sources. Idempotent while active; every failure
  /// is best-effort (logged by code, never fatal) and releases the lifecycle
  /// so the next session acquire retries.
  Future<void> start() async {
    if (_active || _disposed) return;
    // 2C-2 grant is Android-only (desktop has no firebase implementation
    // the guard also keeps a stray Windows call a no-op).
    if (!isAndroid) return;
    _active = true;
    try {
      await initFirebase();
      // N-FIX-5 guard discipline: re-check after EVERY await so a stale
      // start() never emits for a signed-out / disposed lifecycle.
      if (_disposed || !_active) return;
      _openedSub?.cancel();
      _openedSub = messageOpenedApp().listen(_onTap);
      if (_disposed || !_active) return;
      final message = await initialMessage();
      if (_disposed || !_active) return;
      if (message != null) {
        await mountBarrier();
        if (_disposed || !_active) return;
        _emitTap();
      }
    } catch (e) {
      _active = false;
      AdawyLog.error(
        'code=shop.fcm.message_start_failed err=${e.runtimeType}  '
        'tap handling not armed (retry on next session acquire)',
        context: 'shop.fcm_message',
      );
    }
  }

  /// Sign-out / teardown: drop the tap subscriptions. Restart-safe: [start]
  /// works again after. The event stream itself stays OPEN  only [dispose]
  /// closes it.
  Future<void> stop() async {
    if (!_active || _disposed) return;
    _active = false;
    await _openedSub?.cancel();
    _openedSub = null;
  }

  /// TERMINAL teardown: [stop] first, then the event stream closes (its
  /// consumer unsubscribes via onDone / its own dispose).
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await stop();
    await _taps.close();
  }

  void _onTap(RemoteMessage message) {
    // Option 1: the payload is never read  the destination is always the
    // center. A tap racing a stop()/dispose() is dropped (signed out).
    if (_disposed || !_active) return;
    _taps.add(null);
  }

  void _emitTap() {
    if (_disposed || !_active) return;
    _taps.add(null);
  }
}
