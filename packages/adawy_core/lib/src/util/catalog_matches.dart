/// Shared catalog match predicate (REUSE-W2 A5): the character-identical
/// filter body the pack and print catalog cubits carried. Pure function —
/// no Flutter, no cubit, no l10n dependency. Categories are compared with
/// `==` (enum identity), so both apps' category enums pass unchanged.
///
/// [query] is already trim()+lowercase() normalized (the calling cubit's
/// `search` normalizes before the state write and this call).
/// [activeCategory] `null` means "All" (no category filter).
bool catalogMatches({
  required Object? activeCategory,
  required Object? productCategory,
  required String query,
  required String nameAr,
  required String nameEn,
  required String descAr,
  required String descEn,
}) {
  if (activeCategory != null && productCategory != activeCategory) return false;
  if (query.isEmpty) return true;
  return nameAr.toLowerCase().contains(query) ||
      nameEn.toLowerCase().contains(query) ||
      descAr.toLowerCase().contains(query) ||
      descEn.toLowerCase().contains(query);
}
