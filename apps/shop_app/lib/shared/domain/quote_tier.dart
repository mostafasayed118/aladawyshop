/// E4-PERLINE: the two-value tier enum  the wire/DB spelling is lowercase
/// (`retail` | `wholesale`, the SQL check constraint + TS v17 validTier).
/// A line STAMPS its tier at add time (B3: the global tier is copied
/// CONCRETELY, never re-read later) and the stamp is never repriced.
enum QuoteTier {
  retail,
  wholesale;

  /// The wire/DB token (payload line key value, draft + quote_items
  /// columns).
  String get wireName => name;

  /// Absent-safe parse (draft restore + pull applier): null OR unknown
  /// spellings -> null (the line falls back to the strategy/quote default).
  static QuoteTier? tryParse(String? raw) {
    for (final t in QuoteTier.values) {
      if (t.wireName == raw) return t;
    }
    return null;
  }
}

/// Infers the submission tier from the stored snapshot sum: the client
/// computes the tier total FROM the same snapshots (quote_service), so the
/// sum equals exactly one of the two stored totals. Wholesale <= retail per
/// product, so the totals alone cannot disambiguate.
///
/// SHOP-DIP-2: moved verbatim from the receipt page  the CSV service and
/// the history page share this inference, and services code must not import
/// presentation pages.
bool isWholesaleTier({
  required double snapshotSum,
  required double totalRetail,
  required double totalWholesale,
}) => (snapshotSum - totalWholesale).abs() <= (snapshotSum - totalRetail).abs();

/// QUOTES-TIER (schema v17): the stored-first resolver  a quote-level
/// `tier` stamp decides WITHOUT the totals proximity guesswork (the stored
/// value is the submit truth; the inference was only ever the fallback for
/// rows predating the stamp). NULL / unknown spellings fall back to
/// [isWholesaleTier] unchanged, so legacy rows (and the frozen tests pinning
/// them) keep deciding exactly as before.
bool resolveWholesale({
  String? storedTier,
  required double snapshotSum,
  required double totalRetail,
  required double totalWholesale,
}) {
  if (storedTier == 'wholesale') return true;
  if (storedTier == 'retail') return false;
  return isWholesaleTier(
    snapshotSum: snapshotSum,
    totalRetail: totalRetail,
    totalWholesale: totalWholesale,
  );
}
