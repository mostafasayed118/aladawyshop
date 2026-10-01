import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';

import '../../../../shared/domain/contact_models.dart';
import 'contact_repository.dart';

/// Thin Dio wrapper around the `pack-contact` Supabase Edge Function
/// (`<SUPABASE_URL>/functions/v1/pack-contact`).
///
/// The gateway (verify_jwt) accepts the public anon key as the Bearer token;
/// payload validation and the `pack_contact_messages` insert happen
/// server-side (the `ref` column default composes `CT-<year>-<seq>`).
///
/// Auth is sent PER-REQUEST (`Authorization: Bearer <anon>`) so the client
/// works with any Dio — including the shared [DioFactory] instance from DI
/// (which carries apikey/company/retry interceptors), mirroring
/// [PackApiClient] in the quote flow.
class PackContactApiClient {
  PackContactApiClient({
    Dio? dio,
    SupabaseConfig config = SupabaseConfig.fromEnvironment,
  })  : _dio = dio ??
            DioFactory.create(
              company: CompanyConfig('pack'),
              secureStorage: SecureStorageService(),
              baseUrl: '${config.url}/functions/v1',
              apiKey: config.anonKey,
            ),
        _config = config;

  final Dio _dio;
  final SupabaseConfig _config;

  /// POSTs the contact payload (snake_case, as the function expects) and
  /// returns the generated reference (`CT-<year>-<seq>`).
  ///
  /// Throws on any transport/HTTP/validation failure — the repository maps
  /// every throw to [ContactFailure].
  Future<String> submitContact(Map<String, dynamic> payload) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/pack-contact',
      data: payload,
      options: Options(headers: {'Authorization': 'Bearer ${_config.anonKey}'}),
    );
    final ref = res.data?['ref'];
    if (ref is String && ref.isNotEmpty) return ref;
    throw const FormatException('pack-contact: missing ref');
  }
}

/// Production implementation: POSTs the contact form to the `pack-contact`
/// Edge Function. Every throw (transport, HTTP status, validation, malformed
/// body) collapses into [ContactFailure] — the UI has one failure state.
class RemoteContactRepository implements ContactRepository {
  final PackContactApiClient client;

  const RemoteContactRepository(this.client);

  /// snake_case mirror of the Edge Function's expected payload. Exactly the
  /// four fields the function validates — the `website` honeypot must NEVER
  /// be sent (any submission carrying it is rejected 422).
  static Map<String, dynamic> payload(ContactMessage m) => {
        'name': m.name,
        'email': m.email,
        'phone': m.phone,
        'message': m.message,
      };

  @override
  Future<ContactResult> submitContact(ContactMessage message) async {
    try {
      final ref = await client.submitContact(payload(message));
      return ContactSuccess(ref);
    } catch (e) {
      // Same failure shape as the quote flow: generic bilingual message to
      // the UI (via appErrorMessage); the cause goes to the log, never to
      // user-visible strings.
      return ContactFailure(appErrorMessage(e));
    }
  }
}
