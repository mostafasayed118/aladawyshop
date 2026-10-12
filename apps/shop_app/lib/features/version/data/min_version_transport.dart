import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

/// The server-declared minimum-version seam (TIPS-4 force-update)  ONE
/// PostgREST GET for the `app='shop'` row of `app_min_versions`, faked in
/// tests. Mirrors the notifications read transport's wire shape
/// (`packages/adawy_core/lib/src/notifications/notifications_transport.dart`)
/// with ONE posture difference, per the brief: the table is ANON-READABLE
/// (RLS `app_min_versions_read` opens SELECT to anon + authenticated), so
/// the request carries the `apikey` header only  NO member JWT, no
/// Authorization header. The signed-out/demo gate checks the gate too.
///
/// FAIL-OPEN contract: EVERY failure returns null  absent row, table not
/// applied yet (PostgREST 404/42P01 body), offline, 8s timeout, non-200,
/// malformed body  and NOTHING ever throws upward. A dead backend can
/// never brick the app: the gate just stays inactive (idle).
abstract class MinVersionTransport {
  /// The `app='shop'` row, or null on ANY failure (fail-open).
  /// R-AUD-10 (2026-10-12): latest-row-wins - the query pins `order=updated_at.desc` + `limit=1`.
  Future<({String minVersion, bool hard})?> fetchShopMinVersion();
}

class DioMinVersionTransport implements MinVersionTransport {
  final Dio dio;

  /// PostgREST table path (`ShopEndpoints.minVersionsPath` =
  /// `/rest/v1/app_min_versions`).
  final String endpoint;

  /// Supabase publishable/anon key  the gateway rejects requests without
  /// it (the anon-read posture: apikey only, no Bearer).
  final String anonKey;

  /// Hard total cap on the whole fetch (brief: 8s). Constructor param is a
  /// test seam only  production rides the default.
  final Duration timeout;

  DioMinVersionTransport({
    required this.dio,
    required this.endpoint,
    required this.anonKey,
    this.timeout = const Duration(seconds: 8),
  });

  @override
  Future<({String minVersion, bool hard})?> fetchShopMinVersion() async {
    try {
      final res = await dio
          .get<Object>(
            endpoint,
            queryParameters: <String, Object?>{
              'select': 'min_version,hard',
              'app': 'eq.shop',
              'order': 'updated_at.desc',
              'limit': '1',
            },
            options: Options(
              headers: <String, Object?>{'apikey': anonKey},
            ),
          )
          .timeout(timeout);
      final data = res.data is String
          ? _tryDecode(res.data as String)
          : res.data;
      if (data is! List || data.isEmpty) return null;
      final row = data.first;
      if (row is! Map) return null;
      final minVersion = row['min_version'];
      if (minVersion is! String || minVersion.isEmpty) return null;
      // R-FIX-9: STRICT hard guard, mirroring the min_version guard above.
      // `row['hard'] == true` silently degraded a string-typed `hard: 'true'`
      // HARD verdict into a dismissible SOFT banner; anything but a real
      // bool rejects the whole row (fail-open  the gate stays idle).
      final h = row['hard'];
      if (h is! bool) return null;
      return (minVersion: minVersion, hard: h);
    } catch (_) {
      return null; // fail-open: offline / timeout / HTTP error / bad body
    }
  }
}

Object? _tryDecode(String body) {
  try {
    return jsonDecode(body);
  } catch (_) {
    return null;
  }
}
