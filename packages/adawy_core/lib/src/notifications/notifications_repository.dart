// ignore_for_file: prefer_initializing_formals
// (same as the app admin repositories this shared: named params at the
// call-site, `_` fields — the initializer list is intentional).
import 'dart:convert';

import 'package:dio/dio.dart';

import '../net/company_config.dart';
import '../net/dio_factory.dart';
import '../net/supabase_config.dart';
import '../security/secure_storage_service.dart';
import 'adawy_notification.dart';

/// Shared live-read notifications transport (P4 — the former pack 2B-2 /
/// print 2B-3 copy-fork, identical 27/27): ONE PostgREST GET on the
/// injected [endpoint] + ONE POST to the `mark_notifications_read` RPC.
/// No Drift cache, no realtime stream — load-on-open + pull-to-refresh is
/// the whole freshness story; the unread count rides the fetched rows
/// (read_at is null).
///
/// House PostgREST shape, identical to the app admin repositories: token
/// via an INJECTED FUNCTION (the app's `AdminAuth.accessToken` tear-off),
/// 401/403 → the INJECTED app exception (each app keeps its own
/// `*AdminUnauthorized` type — core cannot name it), bare-array body
/// check. Row access is enforced server-side by the notifications RLS
/// policy (user_id = auth.uid()); the client-side user filter below is
/// belt-and-braces on top.
class AdawyNotificationsRepository {
  final Dio _dio;
  final Future<String?> Function() _tokenProvider;

  /// The app's admin-unauthorized exception factory — thrown on a missing
  /// token and on 401/403 so each app's cubit keeps catching ITS type.
  final Exception Function() _unauthorized;

  /// Prefix for the normalized FormatException messages
  /// ('pack-notifications' / 'print-notifications').
  final String _errorContext;

  final String _endpoint;
  final String _columns;

  /// PostgREST page bound — same hygiene as shop's fetchLimit: the feed is
  /// low-volume; the newest 200 rows are the inbox.
  static const fetchLimit = 200;

  /// `mark_notifications_read(p_ids uuid[])` — user_id is hard-pinned
  /// inside the RPC; the client only supplies the ids. Shared by every
  /// company (the RPC is tenant-agnostic), so it is not injected.
  static const _markReadPath = '/rpc/mark_notifications_read';

  /// [company] feeds the fail-closed default Dio (a bare construction
  /// resolves [SupabaseConfig] exactly like the app repositories did);
  /// [endpoint]/[columns] pin the PostgREST shape; [unauthorized] maps a
  /// dead/non-admin session to the app's own exception type; [errorContext]
  /// prefixes the FormatException messages.
  AdawyNotificationsRepository({
    required CompanyConfig company,
    required String endpoint,
    required String columns,
    required Exception Function() unauthorized,
    required String errorContext,
    Dio? dio,
    required Future<String?> Function() tokenProvider,
  }) : _dio = dio ?? _defaultDio(company),
       _tokenProvider = tokenProvider,
       _unauthorized = unauthorized,
       _errorContext = errorContext,
       _endpoint = endpoint,
       _columns = columns;

  /// Explicit-arg composition (APP-CONFIG-MIGRATE M2): callers pass [dio]
  /// (injection always does); a bare construction resolves the config
  /// fail-closed — StateError without the SUPABASE_URL / SUPABASE_ANON_KEY
  /// dart-defines, never an empty base URL.
  static Dio _defaultDio(CompanyConfig company) {
    final config = SupabaseConfig.resolve();
    return DioFactory.create(
      company: company,
      secureStorage: SecureStorageService(),
      baseUrl: '${config.url}/rest/v1',
      apiKey: config.anonKey,
    );
  }

  /// The signed-in user's rows, newest first. Throws on any failure — the
  /// injected unauthorized exception for a dead/non-admin session,
  /// DioException / FormatException otherwise; the app cubits map them to
  /// their failure state.
  Future<List<AdawyNotification>> fetch() async {
    final token = await _tokenProvider();
    if (token == null || token.isEmpty) throw _unauthorized();
    final uid = _uidFromToken(token);
    final List<dynamic> list;
    try {
      // Untyped get: PostgREST answers a bare JSON array, and only an
      // explicit `is! List` check (not a generic cast) can reject a
      // non-array body with a FormatException instead of a Dio throw.
      final res = await _dio.get(
        _endpoint,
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
        throw FormatException('$_errorContext: expected array');
      }
      list = raw;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) throw _unauthorized();
      rethrow;
    }
    try {
      return [
        for (final row in list)
          AdawyNotification.fromMap((row as Map).cast<String, dynamic>()),
      ];
    } on FormatException {
      rethrow;
    } catch (e) {
      // Was an uncaught TypeError (crash DoS on a malformed row). Normalize
      // to FormatException so the UI shows one error state, never a crash.
      throw FormatException('$_errorContext: malformed row: $e');
    }
  }

  /// PESSIMISTIC read receipt (shop's repository shape, no cache layer):
  /// the RPC runs FIRST and the caller stamps its local flags only on
  /// success. Returns true when the receipt landed; a failure is silent
  /// (rows stay unread; the next refresh re-attempts).
  Future<bool> markRead(List<String> ids) async {
    if (ids.isEmpty) return true;
    try {
      final token = await _tokenProvider();
      if (token == null || token.isEmpty) {
        throw _unauthorized();
      }
      final res = await _dio.post(
        _markReadPath,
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
