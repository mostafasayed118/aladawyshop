import 'package:adawy_core/adawy_core.dart';

import '../../../../shared/domain/pack_models.dart';
import 'pack_api_client.dart';

/// Result of submitting a quote request.
sealed class QuoteResult {
  const QuoteResult();
}

class QuoteSuccess extends QuoteResult {
  final String reference;
  const QuoteSuccess(this.reference);
}

class QuoteFailure extends QuoteResult {
  /// Generic bilingual message (via appErrorMessage) — safe for the UI.
  /// The original cause goes to the log, never here.
  final String? detail;
  const QuoteFailure([this.detail]);
}

/// Data source for the Bag Builder. The composition root picks between the
/// demo mock and the Dio-backed [RemotePackRepository] — callers never change.
abstract class PackRepository {
  Future<QuoteResult> submitQuote(BuildSpec spec);
}

/// Demo implementation: simulates the network round-trip and returns a
/// generated reference number (`PK-<year>-<5 digits>`).
class MockPackRepository implements PackRepository {
  static int _seq = 10000;

  @override
  Future<QuoteResult> submitQuote(BuildSpec spec) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final ref = 'PK-${DateTime.now().year}-${_seq++}';
    return QuoteSuccess(ref);
  }
}

/// Production implementation: POSTs the wizard spec to the `pack-quote` Edge
/// Function. Every throw (transport, HTTP status, validation, malformed body)
/// collapses into [QuoteFailure] — the UI has one failure state.
class RemotePackRepository implements PackRepository {
  final PackApiClient client;

  const RemotePackRepository(this.client);

  /// snake_case mirror of the Edge Function's expected payload.
  static Map<String, dynamic> payload(BuildSpec s) => {
        'product': s.product,
        'layers': s.layers ?? '',
        'shape': s.shape ?? '',
        'size': s.size ?? '',
        'material': s.materialFamily ?? '',
        'finish': s.finish ?? '',
        'extras': s.extras,
        'quantity': s.quantity ?? '',
        'first_name': s.firstName,
        'last_name': s.lastName,
        'company': s.company,
        'country': s.country,
        'email': s.email,
        'phone': s.phone,
        'notes': s.notes,
      };

  @override
  Future<QuoteResult> submitQuote(BuildSpec spec) async {
    try {
      final reference = await client.submitQuote(payload(spec));
      return QuoteSuccess(reference);
    } catch (e) {
      // CQ-07: generic bilingual message to the UI; the cause goes to the
      // log inside appErrorMessage, never to user-visible strings.
      return QuoteFailure(appErrorMessage(e));
    }
  }
}
