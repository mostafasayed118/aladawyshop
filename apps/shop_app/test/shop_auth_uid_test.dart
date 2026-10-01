import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/shared/auth/shop_auth_uid.dart';

/// QUOTES-PULL: the uid seam decodes the JWT `sub` claim OFFLINE from the
/// stored session — same family as group_app's ChatIdentityDecoder. A
/// demo-gate token is not a JWT and must resolve to null (ownerless quote,
/// server writes user_id NULL-tolerantly).
void main() {
  String jwt(Map<String, Object?> payload) {
    String enc(Object o) =>
        base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
    return '${enc({'alg': 'HS256', 'typ': 'JWT'})}.${enc(payload)}.sig';
  }

  ShopAuthUid seam({
    bool supabase = true,
    String? token,
    bool sessionThrows = false,
    bool tokenThrows = false,
  }) =>
      ShopAuthUid(
        hasSupabaseSession: () async {
          if (sessionThrows) throw StateError('storage boom');
          return supabase;
        },
        token: () async {
          if (tokenThrows) throw StateError('storage boom');
          return token;
        },
      );

  test('supabase session + valid JWT → uid from the sub claim', () async {
    final s = seam(token: jwt({'sub': 'uid-abc-123', 'email': 'x@y.z'}));
    expect(await s.uid(), 'uid-abc-123');
  });

  test('demo-gate session → null even with a token', () async {
    final s = seam(
      supabase: false,
      token: jwt({'sub': 'uid-abc-123'}),
    );
    expect(await s.uid(), isNull);
  });

  test('demo token (not a JWT) → null', () async {
    final s = seam(token: 'demo_jwt_1727777777777');
    expect(await s.uid(), isNull);
  });

  test('JWT without sub / empty sub → null', () async {
    expect(await seam(token: jwt({'email': 'x@y.z'})).uid(), isNull);
    expect(await seam(token: jwt({'sub': ''})).uid(), isNull);
  });

  test('storage/network failures never throw — null, always', () async {
    expect(
      await seam(sessionThrows: true, token: jwt({'sub': 'u'})).uid(),
      isNull,
    );
    expect(
      await seam(tokenThrows: true, token: jwt({'sub': 'u'})).uid(),
      isNull,
    );
  });
}
