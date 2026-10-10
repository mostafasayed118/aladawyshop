// ignore_for_file: prefer_initializing_formals
// (same as the app admin repositories this shared: named params at the
// call-site, `_` fields — the initializer list is intentional).
import 'package:dio/dio.dart';

import '../net/company_config.dart';
import '../net/dio_factory.dart';
import '../net/supabase_config.dart';
import '../security/secure_storage_service.dart';

/// Shared admin-quotes fetch skeleton (B2 — the former pack/print
/// copy-fork): token gate -> PostgREST GET -> bare-array check -> 401/403
/// -> unauthorized -> FormatException normalization. The MODELS stay
/// app-local (pack's 17-column PackAdminQuote vs print's 14-column
/// PrintAdminQuote are genuinely different table contracts) — this base
/// carries only the FLOW, parameterized by each app's own [endpoint],
/// [columns], [errorContext], [unauthorized] and [parseRow].
///
/// House PostgREST shape, identical to [AdawyNotificationsRepository]'s:
/// token via an INJECTED FUNCTION (the app's `AdminAuth.accessToken`
/// tear-off), 401/403 -> the app's own unauthorized exception (core cannot
/// name it), bare-array body check. Row access is enforced server-side by
/// each table's `*_admin_select` RLS policy; the client-side
/// `company_id = eq.<companyId>` filter below is belt-and-braces on top.
abstract class AdminQuotesRepository<T> {
  final Dio _dio;
  final Future<String?> Function() _tokenProvider;
  final CompanyConfig _company;

  /// Default page size for [fetchQuotes] — PostgREST `limit`. Callers
  /// needing more use [fetchQuotesPage] with an explicit offset.
  static const defaultPageSize = 100;

  /// [company] feeds the fail-closed default Dio (a bare construction
  /// resolves [SupabaseConfig] exactly like the app repositories did) and
  /// the `company_id` belt-and-braces filter; [dio] overrides it
  /// (injection/tests always pass one).
  AdminQuotesRepository({
    required CompanyConfig company,
    Dio? dio,
    required Future<String?> Function() tokenProvider,
  }) : _dio = dio ?? _defaultDio(company),
       _tokenProvider = tokenProvider,
       _company = company;

  /// Explicit-arg composition (APP-CONFIG-MIGRATE M2): callers pass [dio]
  /// (injection/tests always do); a bare construction resolves the config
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

  /// PostgREST table path, e.g. '/pack_quotes'.
  String get endpoint;

  /// Columns the admin console renders — exactly what [parseRow] consumes,
  /// nothing more.
  String get columns;

  /// Prefix for the normalized FormatException messages
  /// ('pack-admin' / 'print-admin').
  String get errorContext;

  /// The app's admin-unauthorized exception factory — thrown on a missing
  /// token and on 401/403 so each app's cubit keeps catching ITS type.
  Exception unauthorized();

  /// App-local row parser — each app's own model fromMap; a malformed row
  /// must surface as FormatException, never a raw TypeError.
  T parseRow(Map<String, Object?> row);

  Future<List<T>> fetchQuotes({int limit = defaultPageSize}) =>
      fetchQuotesPage(limit: limit, offset: 0);

  /// Paged read — `limit`/`offset` map straight to PostgREST so the 100-row
  /// eager table can grow into infinite scroll without a new repository.
  Future<List<T>> fetchQuotesPage({
    int limit = defaultPageSize,
    int offset = 0,
  }) async {
    final token = await _tokenProvider();
    if (token == null || token.isEmpty) throw unauthorized();
    final List<dynamic> list;
    try {
      // Untyped get: PostgREST answers a bare JSON array, and only an
      // explicit `is! List` check (not a generic cast) can reject a
      // non-array body with a FormatException instead of a Dio throw.
      final res = await _dio.get(
        endpoint,
        queryParameters: {
          'company_id': 'eq.${_company.companyId}',
          'select': columns,
          'order': 'created_at.desc',
          'limit': limit,
          if (offset > 0) 'offset': offset,
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final raw = res.data;
      if (raw is! List) {
        throw FormatException('$errorContext: expected array');
      }
      list = raw;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) throw unauthorized();
      rethrow;
    }
    try {
      return [
        for (final row in list) parseRow((row as Map).cast<String, dynamic>()),
      ];
    } on FormatException {
      rethrow;
    } catch (e) {
      // Was an uncaught TypeError (crash DoS on a malformed row). Normalize
      // to FormatException so the UI shows one error state, never a crash.
      throw FormatException('$errorContext: malformed row: $e');
    }
  }
}
