// ignore_for_file: prefer_initializing_formals
// (same as pack_admin_repository/contact_admin_repository: named params at
// the call-site, `_` fields).
import 'dart:convert';

import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';

import '../../admin/data/pack_admin_repository.dart';
import 'pack_notification.dart';

/// NOTIF 2B-2 transport — the pack notification inbox is LIVE-READ
/// (PM-ruled architecture difference from shop/group): ONE PostgREST GET on
/// `notifications` + ONE POST to the `mark_notifications_read` RPC. No
/// Drift cache, no realtime stream — load-on-open + pull-to-refresh is the
/// whole freshness story; the unread count rides the fetched rows
/// (read_at is null).
///
/// House PostgREST shape, identical to [PackAdminRepository]/
/// [ContactAdminRepository]: token via an INJECTED FUNCTION (the
/// `PackAdminAuth.accessToken` tear-off injection.dart already wires),
/// 401/403 → PackAdminUnauthorized, bare-array body check. Row access is
/// enforced server-side by the `notifications_read` RLS policy
/// (user_id = auth.uid()); the client-side user filter below is
/// belt-and-braces on top.
class PackNotificationsRepository {
  final Dio _dio;
  final Future<String?> Function() _tokenProvider;

  /// PostgREST page bound — same hygiene as shop's fetchLimit: the feed is
  /// low-volume; the newest 200 rows are the inbox.
  static const fetchLimit = 200;

  /// Exactly the columns the notifications table carries (2A1/2A2 shape).
  static const _columns =
      'id,company_id,user_id,type,payload,read_at,created_at';

  PackNotificationsRepository({
    Dio? dio,
    required Future<String?> Function() tokenProvider,
  }) : _dio = dio ?? _defaultDio(),
       _tokenProvider = tokenProvider;

  /// Explicit-arg composition (APP-CONFIG-MIGRATE M2): callers pass [dio]
  /// (injection always does); a bare construction resolves the config
  /// fail-closed — StateError without the SUPABASE_URL / SUPABASE_ANON_KEY
  /// dart-defines, never an empty base URL.
  static Dio _defaultDio() {
    final config = SupabaseConfig.resolve();
    return DioFactory.create(
      company: CompanyConfig('pack'),
      secureStorage: SecureStorageService(),
      baseUrl: '${config.url}/rest/v1',
      apiKey: config.anonKey,
    );
  }

  /// The signed-in user's rows, newest first. Throws on any failure —
  /// [PackAdminUnauthorized] for a dead/non-admin session, DioException /
  /// FormatException otherwise; the cubit maps them to its failure state.
  Future<List<PackNotification>> fetch() async {
    final token = await _tokenProvider();
    if (token == null || token.isEmpty) throw const PackAdminUnauthorized();
    final uid = _uidFromToken(token);
    final List<dynamic> list;
    try {
      // Untyped get: PostgREST answers a bare JSON array, and only an
      // explicit `is! List` check (not a generic cast) can reject a
      // non-array body with a FormatException instead of a Dio throw.
      final res = await _dio.get(
        '/notifications',
        queryParameters: {
          'select': _columns,
          'order': 'created_at.desc',
          'limit': fetchLimit,
          // Client filter re-asserted on top of RLS — belt-and-braces;
          // a token without a decodable sub rides RLS alone.
          if (uid != null) 'user_id': 'eq.$uid',
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final raw = res.data;
      if (raw is! List) {
        throw const FormatException('pack-notifications: expected array');
      }
      list = raw;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) throw const PackAdminUnauthorized();
      rethrow;
    }
    try {
      return [
        for (final row in list)
          PackNotification.fromMap((row as Map).cast<String, dynamic>()),
      ];
    } on FormatException {
      rethrow;
    } catch (e) {
      // Was an uncaught TypeError (crash DoS on a malformed row). Normalize
      // to FormatException so the UI shows one error state, never a crash.
      throw FormatException('pack-notifications: malformed row: $e');
    }
  }

  /// PESSIMISTIC read receipt (shop's repository shape, no cache layer):
  /// the RPC runs FIRST and the caller stamps its local flags only on
  /// success. Returns true when the receipt landed; a failure is silent
  /// (rows stay unread; the next refresh re-attempts).
  ///
  /// `mark_notifications_read(p_ids uuid[])` — user_id is hard-pinned
  /// inside the RPC; the client only supplies the ids.
  Future<bool> markRead(List<String> ids) async {
    if (ids.isEmpty) return true;
    try {
      final token = await _tokenProvider();
      if (token == null || token.isEmpty) {
        throw const PackAdminUnauthorized();
      }
      final res = await _dio.post(
        '/rpc/mark_notifications_read',
        data: {'p_ids': ids},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final data = res.data;
      // A scalar RETURNS int rides as a bare JSON number; tolerate a
      // single-element array shape too. Anything else is an unexpected
      // body — fail pessimistically (nothing stamped).
      if (data is num) return true;
      if (data is List && data.isNotEmpty && data.first is num) return true;
      return false;
    } catch (_) {
      return false; // silent retry next refresh
    }
  }

  /// The auth uid, decoded OFFLINE from the access JWT's `sub` claim —
  /// the same posture as shop's ShopAuthUid.uid (no network, no
  /// round-trip; mirrors ChatIdentityDecoder). Never throws: a missing or
  /// malformed token stays null and the fetch rides RLS alone.
  static String? _uidFromToken(String token) {
    try {
      final parts = token.split('.');
      if (parts.length < 2) return null;
      final payload =
          jsonDecode(
                utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
              )
              as Map;
      final sub = payload['sub'];
      return sub is String && sub.isNotEmpty ? sub : null;
    } catch (_) {
      return null;
    }
  }
}
