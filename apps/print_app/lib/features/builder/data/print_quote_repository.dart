import 'package:adawy_core/adawy_core.dart';

import '../../../../shared/domain/print_models.dart';
import '../../../../shared/domain/print_quote_payload.dart';
import 'print_api_client.dart';

/// Result of submitting a print quote request. Semantics verbatim from
/// pack_app: ONE failure state — the stable [PrintQuoteFailure.code] is what
/// the UI localizes (S-7 discipline; backend text never crosses the
/// boundary), the original cause ([PrintQuoteFailure.detail]) goes to the
/// log, never to user-visible strings.
sealed class PrintQuoteResult {
  const PrintQuoteResult();
}

class PrintQuoteSuccess extends PrintQuoteResult {
  final String reference;
  const PrintQuoteSuccess(this.reference);
}

class PrintQuoteFailure extends PrintQuoteResult {
  /// Stable, localizable failure class. Defaults to [EdgeSubmitErrorCode.server]
  /// so existing positional constructions (`PrintQuoteFailure('detail')`)
  /// keep the legacy generic-copy behavior.
  final EdgeSubmitErrorCode code;

  /// Generic bilingual message (via appErrorMessage) — safe for the UI.
  /// The original cause goes to the log, never here.
  final String? detail;
  const PrintQuoteFailure([
    this.detail,
    this.code = EdgeSubmitErrorCode.server,
  ]);
}

/// Data source for the print quote wizard. The composition root picks the
/// implementation — callers never change.
abstract class PrintQuoteRepository {
  Future<PrintQuoteResult> submitQuote(PrintQuoteSpec spec);
}

/// DEMO-ONLY implementation: simulates the network round-trip (600ms) and
/// returns a generated reference number (`PT-<year>-<seq>`). The composition
/// root picks this by default; `--dart-define=PRINT_USE_REMOTE_API=true`
/// switches to the real backend.
class MockPrintQuoteRepository implements PrintQuoteRepository {
  static int _seq = 10000;

  @override
  Future<PrintQuoteResult> submitQuote(PrintQuoteSpec spec) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final ref = 'PT-${DateTime.now().year}-${_seq++}';
    return PrintQuoteSuccess(ref);
  }
}

/// Production implementation: POSTs the wizard spec (snake_case contract,
/// [PrintQuotePayload] v1) to the `print-quote` Edge Function via the shared
/// core seam. Every throw maps to [PrintQuoteFailure] with a stable
/// [EdgeSubmitErrorCode] — network (no response/connection), rejected (422),
/// rateLimited (429), server (5xx/malformed body/missing reference).
class RemotePrintQuoteRepository implements PrintQuoteRepository {
  final PrintApiClient client;

  const RemotePrintQuoteRepository(this.client);

  @override
  Future<PrintQuoteResult> submitQuote(PrintQuoteSpec spec) async {
    try {
      final reference = await client.submitQuote(PrintQuotePayload.of(spec));
      return PrintQuoteSuccess(reference);
    } catch (e) {
      // Generic bilingual message to the UI; the cause goes to the log
      // inside appErrorMessage, never to user-visible strings.
      return PrintQuoteFailure(appErrorMessage(e), edgeSubmitErrorCode(e));
    }
  }
}
