// ignore_for_file: prefer_initializing_formals
// (same as pack_admin_repository: named params at the call-site, `_` fields).
import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';

/// One incoming contact message, exactly as stored in
/// `pack_contact_messages` (20261003120000). Mirrors [PackAdminQuote]'s
/// contract: contact form submissions are to the quotes list what this
/// model is to [PackAdminQuote].
class ContactAdminMessage {
  final String ref;
  final String name;
  final String email;
  final String phone;
  final String message;
  final int createdAt; // epoch ms

  const ContactAdminMessage({
    required this.ref,
    required this.name,
    required this.email,
    required this.phone,
    required this.message,
    required this.createdAt,
  });

  factory ContactAdminMessage.fromMap(Map<String, dynamic> m) {
    // Defensive parsing, identical policy to PackAdminQuote.fromMap:
    // PostgREST shapes drift (created_at as ISO-8601); normalize here so
    // callers only handle FormatException/DioException — a malformed row
    // must never throw a raw TypeError into the UI.
    int createdAtOf(Object? v) {
      if (v is num) return v.toInt();
      if (v is String) {
        final asNum = num.tryParse(v);
        if (asNum != null) return asNum.toInt();
        final asDate = DateTime.tryParse(v);
        if (asDate != null) return asDate.millisecondsSinceEpoch;
      }
      return 0;
    }

    String str(Object? v) => v?.toString() ?? '';
    return ContactAdminMessage(
      ref: str(m['ref']),
      name: str(m['name']),
      email: str(m['email']),
      phone: str(m['phone']),
      message: str(m['message']),
      createdAt: createdAtOf(m['created_at']),
    );
  }
}

/// No usable admin session (signed out, expired, or non-admin): the host
/// screen falls back to the login form — same contract as
/// [PackAdminUnauthorized]; identity is the Supabase user + RLS, the PIN
/// era is over.
class ContactAdminUnauthorized implements Exception {
  const ContactAdminUnauthorized();
}

/// Reads incoming contact messages straight from PostgREST
/// (`pack_contact_messages`) with the admin's own user JWT. Row access is
/// enforced server-side by the `pack_contact_admin_select` RLS policy
/// (TASK CONTACT-ADMIN-1: admins of the 'pack' company read the table;
/// everyone else reads nothing) — writes stay service_role-only via the
/// `pack-contact` Edge Function.
class ContactAdminRepository {
  final Dio _dio;
  final Future<String?> Function() _tokenProvider;

  /// Default page size for [fetchMessages] — PostgREST `limit`.
  static const defaultPageSize = 100;

  ContactAdminRepository({
    Dio? dio,
    required Future<String?> Function() tokenProvider,
  }) : _dio =
           dio ??
           _defaultDio(),
       _tokenProvider = tokenProvider;

  /// Explicit-arg composition (APP-CONFIG-MIGRATE M2): callers pass [dio]
  /// (injection/tests always do); a bare construction resolves the config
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

  /// Columns rendered by the contact section — exactly what
  /// [ContactAdminMessage] parses, nothing more.
  static const _columns = 'ref,name,email,phone,message,created_at';

  /// Newest first, mirroring the quotes console ordering.
  Future<List<ContactAdminMessage>> fetchMessages({
    int limit = defaultPageSize,
  }) async {
    final token = await _tokenProvider();
    if (token == null || token.isEmpty) throw const ContactAdminUnauthorized();
    final List<dynamic> list;
    try {
      // Untyped get: PostgREST answers a bare JSON array, and only an
      // explicit `is! List` check (not a generic cast) can reject a
      // non-array body with a FormatException instead of a Dio throw.
      final res = await _dio.get(
        '/pack_contact_messages',
        queryParameters: {
          'select': _columns,
          'order': 'created_at.desc',
          'limit': limit,
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final raw = res.data;
      if (raw is! List) {
        throw const FormatException('contact-admin: expected array');
      }
      list = raw;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) throw const ContactAdminUnauthorized();
      rethrow;
    }
    try {
      return [
        for (final row in list)
          ContactAdminMessage.fromMap((row as Map).cast<String, dynamic>()),
      ];
    } on FormatException {
      rethrow;
    } catch (e) {
      // Was an uncaught TypeError (crash DoS on a malformed row). Normalize
      // to FormatException so the UI shows one error state, never a crash.
      throw FormatException('contact-admin: malformed row: $e');
    }
  }
}
