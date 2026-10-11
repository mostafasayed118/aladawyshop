import 'dart:convert';

import 'package:dio/dio.dart';

/// QUOTES-LIFECYCLE (R5): injectable read-back transport seam  ONE PostgREST
/// GET per refresh, faked in tests. The service never touches Dio itself.
abstract class QuoteLifecycleTransport {
  /// Current server statuses for the given local quote ids → `{id: status}`.
  ///
  /// [token] is the signed-in member JWT (R1)  the transport is otherwise
  /// stateless so tests can fake the whole seam. Implementations throw on any
  /// failure (the service turns that into a silent no-op, R3) and skip
  /// malformed rows instead of failing the whole page.
  Future<Map<String, String>> fetchStatuses({
    required List<String> ids,
    required String token,
  });
}

/// A read-back attempt failed  status code when the server answered, the
/// DioException type name otherwise (offline / timeout). Never surfaced to
/// the user (R3); the exception only shapes the silent no-op.
class QuoteLifecycleReadException implements Exception {
  final String message;
  const QuoteLifecycleReadException(this.message);
  @override
  String toString() => 'QuoteLifecycleReadException: $message';
}

/// Direct PostgREST GET `…/quotes?select=id,status&id=in.(…)`, RLS
/// `quotes_owner_read` being the gate  no new RPC, no edge function (R1).
/// Same posture as [DioQuotesPullTransport] (`quotesPath` endpoint injected,
/// never hardcoded): `apikey` + `Authorization: Bearer <member JWT>` ride the
/// request headers.
class DioQuoteLifecycleTransport implements QuoteLifecycleTransport {
  final Dio dio;

  /// PostgREST table path (`ShopEndpoints.quotesPath` = `/rest/v1/quotes`).
  final String endpoint;

  /// Supabase publishable/anon key  the gateway rejects requests without it.
  final String anonKey;

  DioQuoteLifecycleTransport({
    required this.dio,
    required this.endpoint,
    required this.anonKey,
  });

  /// Q-FIX-20: PostgREST filters ride the URL — one giant `id=in.(…)` dies
  /// with URI-Too-Long as the history grows. Ids are chunked into
  /// fixed-size requests and the per-chunk `{id: status}` maps are merged
  /// (server ids are unique, chunks cannot collide); any chunk failure
  /// still throws the whole refresh away (the service's silent no-op, R3).
  static const int _chunkSize = 100;

  @override
  Future<Map<String, String>> fetchStatuses({
    required List<String> ids,
    required String token,
  }) async {
    if (ids.isEmpty) return const {};
    final out = <String, String>{};
    for (var i = 0; i < ids.length; i += _chunkSize) {
      final end = (i + _chunkSize < ids.length) ? i + _chunkSize : ids.length;
      out.addAll(await _fetchChunk(ids.sublist(i, end), token));
    }
    return out;
  }

  Future<Map<String, String>> _fetchChunk(
    List<String> ids,
    String token,
  ) async {
    try {
      // `in.(uuid,uuid)`  uuids carry no reserved characters; the same
      // queryParameters encoding style as the quotes pull transport.
      final res = await dio.get<Object>(
        endpoint,
        queryParameters: <String, Object?>{
          'select': 'id,status',
          'id': 'in.(${ids.join(',')})',
        },
        options: Options(
          headers: <String, Object?>{
            'Authorization': 'Bearer $token',
            'apikey': anonKey,
          },
        ),
      );
      final data = res.data is String
          ? _tryDecode(res.data as String)
          : res.data;
      if (data is! List) {
        throw const QuoteLifecycleReadException('expected a JSON list');
      }
      final out = <String, String>{};
      for (final row in data) {
        if (row is! Map) continue;
        final id = row['id'];
        final status = row['status'];
        if (id is String &&
            id.isNotEmpty &&
            status is String &&
            status.isNotEmpty) {
          out[id] = status;
        }
      }
      return out;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      throw QuoteLifecycleReadException(
        status == null ? 'network: ${e.type.name}' : 'HTTP $status',
      );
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
