/// Logical failures of the quotes export — translatable later via
/// AppStrings, never raw exceptions leaking upward.
sealed class QuoteExportFailure {
  const QuoteExportFailure();
}

/// The admin PIN was rejected (Edge Function answered 401).
class QuoteExportUnauthorized extends QuoteExportFailure {
  const QuoteExportUnauthorized();
}

/// Transport-level failure (timeout, connection, 5xx).
class QuoteExportNetwork extends QuoteExportFailure {
  const QuoteExportNetwork();
}

/// The function answered but the body was not a quotes list.
class QuoteExportBadResponse extends QuoteExportFailure {
  const QuoteExportBadResponse();
}

/// Sheet encoding failed inside the writer.
class QuoteExportGeneration extends QuoteExportFailure {
  const QuoteExportGeneration();
}
