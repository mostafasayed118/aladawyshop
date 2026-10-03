import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';

import '../../../../shared/data/edge_fn_client.dart';

/// Thin wrapper around the `pack-quote` Edge Function via the pack-local
/// [EdgeFnClient] (`<SUPABASE_URL>/functions/v1/pack-quote`).
///
/// Pins the quote flow's contract: route `/pack-quote`, reference key
/// `reference` (`PK-<year>-<seq>`).
class PackApiClient {
  /// [config] rides through to [EdgeFnClient] — omitted means
  /// `SupabaseConfig.resolve()` (fail-closed, no committed defaults).
  PackApiClient({Dio? dio, SupabaseConfig? config})
    : _fn = EdgeFnClient('/pack-quote', dio: dio, config: config);

  final EdgeFnClient _fn;

  /// POSTs the wizard payload (snake_case, as the function expects) and
  /// returns the generated reference (`PK-<year>-<seq>`).
  ///
  /// Throws on any transport/HTTP/validation failure — the repository maps
  /// every throw to [QuoteFailure].
  Future<String> submitQuote(Map<String, dynamic> payload) =>
      _fn.submit(payload, responseKey: 'reference');
}
