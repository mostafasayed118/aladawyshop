import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/shared/auth/shop_auth_uid.dart';

/// G5 coverage: the [ShopAuthUid.memberJwt] happy path (shop_auth_uid_test
/// covers uid + the failure families; this file pins the lifecycle
/// read-back: a stored member JWT round-trips when signed in, and resolves
/// to null in every signed-out/demo shape). Additive only — the existing
/// file is untouched.
void main() {
  ShopAuthUid seam({required bool supabase, String? token}) => ShopAuthUid(
    hasSupabaseSession: () async => supabase,
    token: () async => token,
  );

  test('G5: signed-in session returns the stored member JWT as-is', () async {
    const jwt = 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJ1LTcifQ.sig';
    expect(await seam(supabase: true, token: jwt).memberJwt(), jwt);
  });

  test(
    'G5: signed-out (no session) → null without touching the token',
    () async {
      var tokenReads = 0;
      final s = ShopAuthUid(
        hasSupabaseSession: () async => false,
        token: () async {
          tokenReads++;
          return 'whatever';
        },
      );
      expect(await s.memberJwt(), isNull);
      expect(tokenReads, 0);
    },
  );

  test('G5: demo-gated session → null (ownerless-quote posture)', () async {
    expect(
      await seam(supabase: false, token: 'demo_jwt_1727777777777').memberJwt(),
      isNull,
    );
  });

  test('G5: null token on a supabase session → null, never a throw', () async {
    expect(await seam(supabase: true).memberJwt(), isNull);
  });
}
