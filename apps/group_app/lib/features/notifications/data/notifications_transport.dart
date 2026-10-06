import 'dart:convert';

import 'package:dio/dio.dart';

/// Notifications server seam (NOTIF 2B-1) — ONE PostgREST GET for the
/// cache sync + ONE RPC POST for the read receipt, faked in tests. The
/// repository never touches Dio itself (same seam posture as the chat
/// send/staff transports: the member JWT + anon key ride the headers;
/// RLS is the gate).
abstract class NotificationsTransport {
  /// The signed-in user's rows, newest first (`order=created_at.desc`).
  ///
  /// [userId] is the CLIENT filter (`user_id=eq.<uid>`), re-asserted on top
  /// of the server's RLS (`user_id = auth.uid()`) — belt-and-braces per the
  /// task brief; null (uid unresolvable) rides RLS alone. Rows are returned
  /// RAW (the repository owns the defensive parse). Throws on any failure —
  /// the repository turns that into a silent no-op.
  Future<List<Map<String, dynamic>>> fetchRows({
    required String token,
    String? userId,
  });

  /// `mark_notifications_read(p_ids uuid[])` — returns the count the server
  /// marked (authenticated execute; user_id is hard-pinned inside the RPC).
  /// Throws on failure — the pessimistic receipt flow stamps nothing.
  Future<int> markRead({required List<String> ids, required String token});
}

/// A read/parse attempt failed — status code when the server answered, the
/// DioException type name otherwise (offline / timeout). Never surfaced to
/// the user; the repository's silent no-op is the only consumer.
class NotificationsTransportException implements Exception {
  final String message;
  const NotificationsTransportException(this.message);
  @override
  String toString() => 'NotificationsTransportException: $message';
}

/// Direct PostgREST transport over the shared Dio (same header discipline
/// as the chat transports: `apikey` + `Authorization: Bearer <member JWT>`;
/// the shared factory already carries `X-Company-ID`/`apikey` bases).
class DioNotificationsTransport implements NotificationsTransport {
  final Dio dio;

  /// Supabase publishable/anon key — the gateway rejects requests without it.
  final String anonKey;

  /// PostgREST table path — the group endpoint-constant pattern (relative
  /// like the chat transports' `/rest/v1/...`; the shared Dio's baseUrl is
  /// the project root).
  static const _endpoint = '/rest/v1/notifications';

  /// PostgREST RPC path (`mark_notifications_read(p_ids uuid[])`).
  static const _rpcEndpoint = '/rest/v1/rpc/mark_notifications_read';

  /// Cache-bound hygiene: the mirror keeps the NEWEST page, newest first.
  /// The chat_message feed is low-volume; a bound keeps a long-lived
  /// device's cache from growing without end. Server rows beyond the page
  /// are simply absent from the cache (the server is the truth).
  static const fetchLimit = 200;

  DioNotificationsTransport({required this.dio, required this.anonKey});

  @override
  Future<List<Map<String, dynamic>>> fetchRows({
    required String token,
    String? userId,
  }) async {
    try {
      final res = await dio.get<Object>(
        _endpoint,
        queryParameters: <String, Object?>{
          'select': 'id,company_id,user_id,type,payload,read_at,created_at',
          'order': 'created_at.desc',
          'limit': fetchLimit,
          if (userId != null && userId.isNotEmpty) 'user_id': 'eq.$userId',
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
        throw const NotificationsTransportException('expected a JSON list');
      }
      return [
        for (final row in data)
          if (row is Map) Map<String, dynamic>.from(row),
      ];
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      throw NotificationsTransportException(
        status == null ? 'network: ${e.type.name}' : 'HTTP $status',
      );
    }
  }

  @override
  Future<int> markRead({
    required List<String> ids,
    required String token,
  }) async {
    try {
      final res = await dio.post<Object>(
        _rpcEndpoint,
        data: <String, Object?>{'p_ids': ids},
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
      // A scalar RETURNS int rides as a bare JSON number; be tolerant of a
      // single-element array shape too.
      if (data is num) return data.toInt();
      if (data is List && data.isNotEmpty && data.first is num) {
        return (data.first as num).toInt();
      }
      throw const NotificationsTransportException('unexpected RPC body');
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      throw NotificationsTransportException(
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
