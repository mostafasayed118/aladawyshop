import 'package:adawy_auth/adawy_auth.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/shared/routing/router.dart';

/// AUTH-CYCLE G1 (Task D): the router's central auth-gate redirect matrix.
///
/// [gateRedirect] is the PURE predicate behind [buildShopRouter]'s redirect
/// closure — identical inputs, identical decisions, zero widgets pumped
/// (the full-router pump attempts hung the FakeAsync zone: flutter_animate
/// stagger delays + an auth-cubit close order that deadlocks against the
/// refreshListenable subscription — all documented in the PM close-out).
///
/// The predicate reads [AuthState] only — never storage, never the network.
void main() {
  const public = {
    '/login',
    '/otp',
    '/pattern-setup',
    '/pattern-lock',
    '/biometric',
    '/forgot-password',
    '/sign-up',
  };
  const private = [
    '/home',
    '/home/quote',
    '/home/scan',
    '/home/product/X',
    '/home/quotes',
    '/home/quotes/1',
    '/cart',
    '/invoices',
    '/account',
    '/notifications',
    '/account/passkeys',
  ];

  group('restoring (boot): no redirect anywhere', () {
    const s = AuthState(status: AuthStatus.initial, restoring: true);
    test('stays on /login', () {
      expect(gateRedirect(s, '/login'), isNull);
    });
    test('a /home deep link is NOT bounced mid-restore', () {
      expect(gateRedirect(s, '/home'), isNull);
    });
    test('an unknown route is NOT bounced mid-restore', () {
      expect(gateRedirect(s, '/does-not-exist'), isNull);
    });
  });

  group('authenticated: the whole public set lands /home', () {
    const s = AuthState(status: AuthStatus.authenticated);
    for (final route in public) {
      test('$route → /home', () {
        expect(gateRedirect(s, route), '/home');
      });
    }
  });

  group('authenticated: private routes stay put', () {
    const s = AuthState(status: AuthStatus.authenticated);
    for (final route in private) {
      test('$route stays', () {
        expect(gateRedirect(s, route), isNull);
      });
    }
  });

  group('signed out: public stays, private bounces to /login', () {
    const s = AuthState(status: AuthStatus.initial);
    for (final route in public) {
      test('$route stays', () {
        expect(gateRedirect(s, route), isNull);
      });
    }
    for (final route in private) {
      test('$route → /login', () {
        expect(gateRedirect(s, route), '/login');
      });
    }
    test('unknown fails closed to /login', () {
      expect(gateRedirect(s, '/does-not-exist'), '/login');
    });
  });

  group('mid-gate layers (not authenticated): gate open, scope locked', () {
    for (final status in [
      AuthStatus.otpRequired,
      AuthStatus.patternSetup,
      AuthStatus.patternRequired,
      AuthStatus.biometricRequired,
    ]) {
      test('$status: /otp reachable, /home locked', () {
        final s = AuthState(status: status);
        expect(gateRedirect(s, '/otp'), isNull);
        expect(gateRedirect(s, '/home'), '/login');
      });
    }
    test('loading: same as signed out (no silent private access)', () {
      const s = AuthState(status: AuthStatus.loading);
      expect(gateRedirect(s, '/otp'), isNull);
      expect(gateRedirect(s, '/home'), '/login');
    });
    test('error: same as signed out', () {
      const s = AuthState(status: AuthStatus.error);
      expect(gateRedirect(s, '/forgot-password'), isNull);
      expect(gateRedirect(s, '/home'), '/login');
    });
  });
}
