// TIPS-4 force-update: PURE, dependency-free semver comparison. No Dart
// `version` package (NO new pub dependencies — PM grant)  a dot-split
// numeric compare is everything the gate needs.
//
// Rules (disclosed):
// - Build metadata (`+...`) is IGNORED on both sides (semver: metadata does
//   not affect precedence)  `1.0.0` == `1.0.0+1`.
// - Dot-split NUMERIC segment compare; missing segments read as 0
//   (`1.2` == `1.2.0`).
// - INVALID input (non-numeric segment, negative, empty, whitespace-only
//   segment) degrades that WHOLE side to `0.0.0` — the comparison stays
//   total, never throws. The gate treats an unparsable server row the same
//   way it treats a failed fetch (fail-open), and this function keeps that
//   posture for any caller.
// - PRE-RELEASE server versions (R-FIX-11, disclosed): a pre-release
//   segment (`2.0.0-beta`) IS a non-numeric segment, so that side reads
//   `0.0.0` — a pre-release min-version never triggers the gate over any
//   real local version (fail-open by design: pre-release minimums are
//   never declared; a proper semver pre-release ordering is out of scope).
// - Leading zeros are numeric (`01` == `1`); the whole string is trimmed.

/// -1 when `a` is older than `b`, 0 when equal, 1 when newer.
int compareSemver(String a, String b) {
  final sa = _segments(a);
  final sb = _segments(b);
  final len = sa.length > sb.length ? sa.length : sb.length;
  for (var i = 0; i < len; i++) {
    final x = i < sa.length ? sa[i] : 0;
    final y = i < sb.length ? sb[i] : 0;
    if (x != y) return x < y ? -1 : 1;
  }
  return 0;
}

/// Numeric segments of one version  `[0, 0, 0]` for any invalid input.
List<int> _segments(String version) {
  // Build metadata (`+...`) never participates in precedence.
  final core = version.split('+').first.trim();
  final out = <int>[];
  for (final part in core.split('.')) {
    final n = int.tryParse(part);
    if (n == null || n < 0) return const [0, 0, 0];
    out.add(n);
  }
  return out;
}
