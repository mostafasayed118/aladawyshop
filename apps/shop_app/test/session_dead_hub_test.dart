import 'dart:async';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/injection.dart';

/// AUTH-CYCLE G2→G1 (Task D): [SessionDeadHub] is the mutable holder bridging
/// the interceptor (constructed BEFORE the cubit) to the live AuthCubit —
/// `onSessionDead: sessionDeadHub.fire` at injection, `() =>
/// unawaited(cubit.restore())` at app.dart create. These tests pin the hub's
/// unit contract and the ONE behavioral chain that matters: a dead refresh
/// grant clears storage FIRST, fires, and the cubit's restore on the emptied
/// store emits the final signed-out state (`const AuthState()`) — the state
/// whose router redirect lands /login. Fakes only, no platform channels.

/// In-memory storage — SecureStorageService needs a platform channel.
class _Memory extends FlutterSecureStorage {
  final Map<String, String> map = <String, String>{};
  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => map[key];
  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      map.remove(key);
    } else {
      map[key] = value;
    }
  }

  @override
  Future<void> deleteAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => map.clear();
}

const _config = AuthConfig(
  demoEmail: 'demo@adawygroup.com',
  demoPassword: 'demo-pass',
  demoOtp: '123456',
);

void main() {
  group('SessionDeadHub — unit contract', () {
    test('set + fire invokes the callback exactly once', () {
      final hub = SessionDeadHub();
      var calls = 0;
      hub.onSessionDead = () => calls++;
      hub.fire();
      expect(calls, 1);
    });

    test('fire with NO callback set is a null-safe no-op', () {
      // Never throws — the interceptor fires unconditionally on refresh death.
      SessionDeadHub().fire();
    });

    test('set null clears the holder — fire is a no-op afterwards', () {
      final hub = SessionDeadHub();
      var calls = 0;
      hub.onSessionDead = () => calls++;
      hub.onSessionDead = null;
      hub.fire();
      expect(calls, 0);
    });

    test('the LATEST callback wins (re-wiring across cubit lifecycles)', () {
      final hub = SessionDeadHub();
      var first = 0;
      var second = 0;
      hub.onSessionDead = () => first++;
      hub.onSessionDead = () => second++;
      hub.fire();
      expect(first, 0);
      expect(second, 1);
    });
  });

  test(
    'G2→G1 chain: hub fire → cubit.restore() on an emptied store → final signed-out state',
    () async {
      final mem = _Memory();
      final store = SecureStorageService(mem);
      final cubit = AuthCubit(AuthRepository(store, _config), store);

      // A LIVE session was restored at boot: authenticated.
      await store.saveSupabaseSession(
        accessToken: 'real-access-token',
        refreshToken: 'real-refresh',
      );
      await cubit.restore();
      expect(cubit.state.status, AuthStatus.authenticated);
      expect(cubit.state.restoring, isFalse);

      // The app-level wiring (app.dart): fire → re-run restore.
      final hub = SessionDeadHub();
      hub.onSessionDead = () => unawaited(cubit.restore());

      // The interceptor's G2 contract: clear storage BEFORE firing.
      await store.clear();
      hub.fire();

      // restore() is fire-and-forget at the call site — let it land.
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state, const AuthState());
      expect(cubit.state.status, AuthStatus.initial);
      expect(cubit.state.restoring, isFalse);
      await cubit.close();
    },
  );
}
