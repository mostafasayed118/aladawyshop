import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';

/// Thin wrapper around the `print-quote` Edge Function via the shared
/// [EdgeFnClient] (`<SUPABASE_URL>/functions/v1/print-quote`) — the same
/// core seam pack's quote/contact clients ride (PRINT-BACKEND-SEAM).
///
/// Pins the print quote flow's contract: route `/print-quote`, reference key
/// `reference` (`PT-<year>-<seq>` — mock parity, design ruling 6).
class PrintApiClient {
  /// [config] rides through to [EdgeFnClient] — omitted means
  /// `SupabaseConfig.resolve()` (fail-closed, no committed defaults).
  PrintApiClient({Dio? dio, SupabaseConfig? config})
    : _fn = EdgeFnClient(
        '/print-quote',
        company: CompanyConfig('print'),
        dio: dio,
        config: config,
      );

  final EdgeFnClient _fn;

  /// POSTs the wizard payload (snake_case, [PrintQuotePayload] v1) and
  /// returns the generated reference (`PT-<year>-<seq>`).
  ///
  /// Throws on any transport/HTTP/validation failure — the repository maps
  /// every throw to [PrintQuoteFailure] with its stable code.
  Future<String> submitQuote(Map<String, dynamic> payload) =>
      _fn.submit(payload, responseKey: 'reference');
}
