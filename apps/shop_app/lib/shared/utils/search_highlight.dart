// CATALOG-UX round 2 (2026-10-03): Arabic-aware search matching + the
// on-card highlight range.
//
// Matching used to be a raw `contains` over the display haystack — a user
// typing 'اكياس' without the hamza never matched 'أكياس', and diacritics in
// a name hid it from every query. [normalizeSearchText] folds the common
// Arabic spelling variants; [matchRange] maps a match found in the
// NORMALIZED text back to a range in the RAW string so the card can style
// exactly the matched characters without altering the displayed name.

/// Whether [ch] is a mark dropped entirely from the normalized form:
/// tashkeel (fathatan..sukun), superscript alef, tatweel.
bool _isDroppedMark(int ch) =>
    (ch >= 0x064B && ch <= 0x065F) || ch == 0x0670 || ch == 0x0640;

/// Folds [ch] onto its canonical form; Latin upper→lower. Unmapped
/// characters (digits, symbols, non-BMP surrogates) pass through 1:1.
int _fold(int ch) {
  const hamzaToAlef = {0x0623, 0x0625, 0x0622, 0x0671};
  if (hamzaToAlef.contains(ch)) return 0x0627; // أ إ آ ٱ -> ا
  if (ch == 0x0624) return 0x0648; // ؤ -> و
  if (ch == 0x0626 || ch == 0x0649) return 0x064A; // ئ ى -> ي
  if (ch == 0x0629) return 0x0647; // ة -> ه
  if (ch >= 0x41 && ch <= 0x5A) return ch + 0x20; // A-Z -> a-z
  return ch;
}

/// The normalized search form of [text] — fold Arabic variants, drop
/// tashkeel/tatweel, lowercase Latin. Idempotent.
String normalizeSearchText(String text) {
  final out = StringBuffer();
  for (final ch in text.runes) {
    if (ch >= 0xD800 && ch <= 0xDFFF) {
      // Surrogate half — pass through (folding is BMP-only).
      out.writeCharCode(ch);
      continue;
    }
    if (_isDroppedMark(ch)) continue;
    out.writeCharCode(_fold(ch));
  }
  return out.toString();
}

/// Half-open [start, end) range in the ORIGINAL [text] whose characters
/// match [query] under normalization, or null when there is no match.
///
/// Only BMP-safe indices are produced: folded output is 1 code unit per
/// source position (surrogate pairs pass through as 2), so a returned range
/// always starts/ends on real character boundaries.
(int, int)? matchRange(String text, String query) {
  final q = normalizeSearchText(query.trim());
  if (q.isEmpty) return null;
  final codes = <int>[];
  final origins = <int>[];
  for (var i = 0; i < text.length; i++) {
    final ch = text.codeUnitAt(i);
    if (_isDroppedMark(ch)) continue;
    codes.add(_fold(ch));
    origins.add(i);
  }
  if (q.length > codes.length) return null;
  for (var i = 0; i + q.length <= codes.length; i++) {
    var hit = true;
    for (var j = 0; j < q.length; j++) {
      if (codes[i + j] != q.codeUnitAt(j)) {
        hit = false;
        break;
      }
    }
    if (hit) return (origins[i], origins[i + q.length - 1] + 1);
  }
  return null;
}
