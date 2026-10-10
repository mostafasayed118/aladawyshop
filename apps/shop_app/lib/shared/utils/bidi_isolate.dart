// L10N-MANDATE-2 (2026-10-10): bidi isolation for embedded number runs.
//
// A grouped phone like '01X XXXX XXXX' inside an RTL sentence fragments
// into several European-number runs separated by spaces — the Unicode
// bidi algorithm then REORDERS the segments visually (the tail group
// paints before the head). Widget-level `Directionality` cannot fix this:
// the phone is a mid-string run of one Text, not a widget. The UAX #9
// isolates (LRI U+2066 … PDI U+2069) resolve the enclosed run as an
// independent LTR paragraph without touching the surrounding sentence.

/// Wraps [value] in LRI…PDI so it renders in logical order inside any
/// surrounding paragraph direction. Invisible characters only — the
/// returned string still substring-matches the bare value.
String ltrRun(String value) => '\u2066$value\u2069';

/// Null-tolerant form for interpolated data that may be absent.
String? ltrRunOf(String? value) => value == null ? null : ltrRun(value);
