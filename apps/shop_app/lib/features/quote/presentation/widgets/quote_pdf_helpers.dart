part of '../pages/quote_page.dart';

/// SHOP-TRIM-2: library-private standalone helpers moved verbatim from
/// quote_page.dart under the 500L cap (AGENTS.md §4 rule 8). Same part
/// library — no visibility or behavior change.

/// Amiri ships as a bundled asset — load it ONCE per process (audit #3:
/// every PDF action re-read it). A cached Future dedupes concurrent
/// callers too; PDF output is unchanged.
Future<ByteData>? _amiriFontCache;

Future<ByteData> _amiriFont() =>
    _amiriFontCache ??= rootBundle.load('assets/fonts/Amiri-Regular.ttf');

/// B10-1: blank → null so the payload key stays clean.
String? _blankNull(String v) {
  final t = v.trim();
  return t.isEmpty ? null : t;
}
