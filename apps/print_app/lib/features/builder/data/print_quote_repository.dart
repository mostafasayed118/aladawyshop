import '../../../../shared/domain/print_models.dart';

/// Result of submitting a print quote request. Semantics verbatim from
/// pack_app: ONE failure state — the generic message is safe for the UI,
/// the original cause ([PrintQuoteFailure.detail]) goes to the log, never
/// to user-visible strings.
sealed class PrintQuoteResult {
  const PrintQuoteResult();
}

class PrintQuoteSuccess extends PrintQuoteResult {
  final String reference;
  const PrintQuoteSuccess(this.reference);
}

class PrintQuoteFailure extends PrintQuoteResult {
  final String? detail;
  const PrintQuoteFailure([this.detail]);
}

/// Data source for the print quote wizard. The composition root picks the
/// implementation — callers never change.
abstract class PrintQuoteRepository {
  Future<PrintQuoteResult> submitQuote(PrintQuoteSpec spec);
}

/// DEMO-ONLY implementation: simulates the network round-trip (600ms) and
/// returns a generated reference number (`PT-<year>-<seq>`). Never point
/// real users at this — the PRINT_USE_REMOTE_API flag in injection.dart is
/// reserved for the remote repository (pack_app pattern), which does not
/// exist yet.
class MockPrintQuoteRepository implements PrintQuoteRepository {
  static int _seq = 10000;

  @override
  Future<PrintQuoteResult> submitQuote(PrintQuoteSpec spec) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final ref = 'PT-${DateTime.now().year}-${_seq++}';
    return PrintQuoteSuccess(ref);
  }
}
