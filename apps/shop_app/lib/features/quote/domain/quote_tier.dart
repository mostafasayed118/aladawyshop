/// Infers the submission tier from the stored snapshot sum: the client
/// computes the tier total FROM the same snapshots (quote_service), so the
/// sum equals exactly one of the two stored totals. Wholesale <= retail per
/// product, so the totals alone cannot disambiguate.
///
/// SHOP-DIP-2: moved verbatim from the receipt page — the CSV service and
/// the history page share this inference, and services code must not import
/// presentation pages.
bool isWholesaleTier({
  required double snapshotSum,
  required double totalRetail,
  required double totalWholesale,
}) => (snapshotSum - totalWholesale).abs() <= (snapshotSum - totalRetail).abs();
