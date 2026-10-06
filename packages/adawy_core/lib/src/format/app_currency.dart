/// EGP money formatting (TASK UI-KIT-R1) — pure Dart, no flutter/intl dep.
///
/// Complements the number-only `formatEgp` (kept for existing call sites;
/// NO adoption of this class is in scope yet — R2 wires call sites):
///
/// - digits: ar renders Arabic-Indic numerals (٠-٩), en Western (0-9);
/// - grouping: 3-digit groups, `٬` (U+066C) for ar / `,` for en;
/// - decimals: integral values render bare (30, not 30.0 — the W3 U-2
///   semantics); fractional values render exactly 2 decimals, separator
///   `٫` (U+066B) for ar / `.` for en;
/// - EGP placement: en prefixes the label ("EGP 250"), ar suffixes it
///   ("٢٥٠ ج.م" — the house `str.egp` AR token);
/// - sign: minus before the digits, never attached to the label.
enum AppCurrencyLocale { ar, en }

class AppCurrency {
  final AppCurrencyLocale locale;

  const AppCurrency(this.locale);

  static const AppCurrency ar = AppCurrency(AppCurrencyLocale.ar);
  static const AppCurrency en = AppCurrency(AppCurrencyLocale.en);

  static const List<String> _arDigits = [
    '٠',
    '١',
    '٢',
    '٣',
    '٤',
    '٥',
    '٦',
    '٧',
    '٨',
    '٩',
  ];

  /// Formats [v] as localized EGP money.
  String format(num v) {
    final isAr = locale == AppCurrencyLocale.ar;
    final negative = v.isNegative;
    final abs = v.abs();
    final integral = abs == abs.roundToDouble();
    final body = integral
        ? _groupDigits(abs.toInt().toString(), isAr)
        : _fractional(abs, isAr);
    final signed = negative ? '-$body' : body;
    return isAr ? '$signed ج.م' : 'EGP $signed';
  }

  String _fractional(num abs, bool isAr) {
    final parts = abs.toStringAsFixed(2).split('.');
    final dec = isAr ? '٫' : '.';
    return '${_groupDigits(parts[0], isAr)}$dec${_mapDigits(parts[1], isAr)}';
  }

  String _groupDigits(String digits, bool isAr) {
    final sep = isAr ? '٬' : ',';
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      buf.write(_mapDigit(digits[i], isAr));
      final remaining = digits.length - 1 - i;
      if (remaining > 0 && remaining % 3 == 0) buf.write(sep);
    }
    return buf.toString();
  }

  String _mapDigits(String s, bool isAr) =>
      s.split('').map((c) => _mapDigit(c, isAr)).join();

  String _mapDigit(String c, bool isAr) {
    if (!isAr) return c;
    final i = int.parse(c);
    return _arDigits[i];
  }
}
