import 'dart:convert';

import 'package:dio/dio.dart';

import 'coupon_engine.dart';

/// Server coupon catalog seam (SHOP-CLOSE-LOOP): the PRODUCTION source of
/// applicable coupons  one PostgREST GET over the `coupons` table, member
/// JWT + RLS as the gate  replacing the old client-only demo catalog.
///
/// Seam shape mirrors `ShopAuthUid`/`QuoteLifecycleService`: FUNCTIONS are
/// injected (the token resolver), never the storage object, so tests fake
/// the whole thing without platform channels.
///
/// SILENT-EMPTY contract: ANY failure (no session, offline, HTTP error,
/// non-list body, malformed rows) returns an empty list  never throws, no
/// error UI. The consumer degrades gracefully: a coupon apply against an
/// empty catalog is the typed [CouponFailure.invalid] → the existing
/// `str.couponInvalid` line, and submission never blocks on catalog health.
abstract class CouponCatalog {
  Future<List<CouponDefinition>> fetch();
}

/// Direct PostgREST GET
/// `…/coupons?company_id=eq.<company>&deleted_at=is.null&select=code,amount,expires_at`.
/// The `apikey` (publishable anon key) + `Authorization: Bearer <member JWT>`
/// headers ride the request  same header discipline as the quotes
/// lifecycle transport.
class DioCouponCatalog implements CouponCatalog {
  final Dio dio;

  /// PostgREST table path (`ShopEndpoints.couponsPath` = `/rest/v1/coupons`).
  final String endpoint;

  /// Supabase publishable/anon key  the gateway rejects requests without it.
  final String anonKey;

  /// The signed-in member JWT resolver (`ShopAuthUid.memberJwt`)  null
  /// (demo/offline gate) short-circuits to an empty catalog, no request.
  final Future<String?> Function() resolveToken;

  /// Tenant filter (`company_id=eq.<companyId>`)  the same tenant identity
  /// every other shop request carries via `X-Company-ID`.
  final String companyId;

  DioCouponCatalog({
    required this.dio,
    required this.endpoint,
    required this.anonKey,
    required this.resolveToken,
    required this.companyId,
  });

  @override
  Future<List<CouponDefinition>> fetch() async {
    try {
      final token = await resolveToken();
      if (token == null || token.isEmpty) return const [];
      final res = await dio.get<Object>(
        endpoint,
        queryParameters: <String, Object?>{
          'company_id': 'eq.$companyId',
          'deleted_at': 'is.null',
          'select': 'code,amount,expires_at',
        },
        options: Options(
          headers: <String, Object?>{
            'Authorization': 'Bearer $token',
            'apikey': anonKey,
          },
        ),
      );
      final data = res.data is String
          ? jsonDecode(res.data as String)
          : res.data;
      if (data is! List) return const [];
      final out = <CouponDefinition>[];
      for (final row in data) {
        if (row is! Map) continue; // skip malformed rows, keep the rest
        final def = _fromRow(row);
        if (def != null) out.add(def);
      }
      return out;
    } catch (_) {
      return const []; // silent-empty (offline / 401 / 404 / 5xx / bad body)
    }
  }

  /// Server rows are AMOUNT-ONLY  [CouponKind.fixed]. The engine keeps
  /// percent support, but the server registry never sends one (the discount
  /// is computed SERVER-side as `least(coupon.amount, chosen-tier gross)`).
  /// `expires_at` is a BIGINT epoch-ms (null = no expiry); legacy ISO
  /// strings still parse.
  CouponDefinition? _fromRow(Map<Object?, Object?> row) {
    final code = row['code'];
    final amount = row['amount'];
    if (code is! String || code.isEmpty) return null;
    if (amount is! num) return null;
    final expires = row['expires_at'];
    return CouponDefinition(
      code: code,
      kind: CouponKind.fixed,
      value: amount.toDouble(),
      validUntil: expires is num
          ? DateTime.fromMillisecondsSinceEpoch(expires.toInt())
          : expires is String
              ? DateTime.tryParse(expires)
              : null,
    );
  }
}
