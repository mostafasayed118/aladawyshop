import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';

import '../../../../shared/domain/contact_models.dart';
import 'contact_repository.dart';

/// Thin wrapper around the `pack-contact` Edge Function via the shared
/// [EdgeFnClient] (`<SUPABASE_URL>/functions/v1/pack-contact`) — hoisted to
/// adawy_core once it gained a second consumer (PRINT-BACKEND-SEAM).
///
/// Pins the contact flow's contract: route `/pack-contact`, reference key
/// `ref` (the `ref` column default composes `CT-<year>-<seq>`).
class PackContactApiClient {
  /// [config] rides through to [EdgeFnClient] — omitted means
  /// `SupabaseConfig.resolve()` (fail-closed, no committed defaults).
  PackContactApiClient({Dio? dio, SupabaseConfig? config})
    : _fn = EdgeFnClient(
        '/pack-contact',
        company: CompanyConfig('pack'),
        dio: dio,
        config: config,
      );

  final EdgeFnClient _fn;

  /// POSTs the contact payload (snake_case, as the function expects) and
  /// returns the generated reference (`CT-<year>-<seq>`).
  ///
  /// Throws on any transport/HTTP/validation failure — the repository maps
  /// every throw to [ContactFailure].
  Future<String> submitContact(Map<String, dynamic> payload) =>
      _fn.submit(payload, responseKey: 'ref');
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
