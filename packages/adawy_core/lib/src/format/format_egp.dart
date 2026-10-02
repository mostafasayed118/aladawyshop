/// Integral-aware money formatting (W3 U-2, group_app's `_egp` semantics):
/// integer values render without decimals (30, not 30.0 — seed prices are
/// integers while the models keep double for safety); fractional values
/// keep their natural `toString`. Callers append the localized currency
/// label themselves (`str.egp`) — this helper formats the NUMBER only.
String formatEgp(num v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();
