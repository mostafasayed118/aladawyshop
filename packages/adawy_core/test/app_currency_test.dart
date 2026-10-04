import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppCurrency.en (Western digits, EGP prefix)', () {
    const c = AppCurrency.en;

    test('integral value renders bare digits, no decimals', () {
      expect(c.format(250), 'EGP 250');
    });

    test('integral double keeps the W3 U-2 semantics (30.0 -> 30)', () {
      expect(c.format(30.0), 'EGP 30');
    });

    test('fractional value renders exactly 2 decimals', () {
      expect(c.format(12.5), 'EGP 12.50');
      expect(c.format(0.1), 'EGP 0.10');
    });

    test('thousands grouping with commas', () {
      expect(c.format(1250), 'EGP 1,250');
      expect(c.format(1234567), 'EGP 1,234,567');
      expect(c.format(1234567.89), 'EGP 1,234,567.89');
    });

    test('negative places the minus on the digits, not the label', () {
      expect(c.format(-250), 'EGP -250');
      expect(c.format(-12.5), 'EGP -12.50');
    });

    test('zero is bare', () {
      expect(c.format(0), 'EGP 0');
    });
  });

  group('AppCurrency.ar (Arabic-Indic digits, ج.م suffix)', () {
    const c = AppCurrency.ar;

    test('integral value renders Arabic-Indic digits after the label', () {
      expect(c.format(250), '٢٥٠ ج.م');
    });

    test('integral double renders bare (30.0 -> ٣٠ ج.م)', () {
      expect(c.format(30.0), '٣٠ ج.م');
    });

    test('fractional value uses the Arabic decimal separator', () {
      expect(c.format(12.5), '١٢٫٥٠ ج.م');
      expect(c.format(0.1), '٠٫١٠ ج.م');
    });

    test('thousands grouping with the Arabic thousands separator', () {
      expect(c.format(1250), '١٬٢٥٠ ج.م');
      expect(c.format(1234567), '١٬٢٣٤٬٥٦٧ ج.م');
      expect(c.format(1234567.89), '١٬٢٣٤٬٥٦٧٫٨٩ ج.م');
    });

    test('negative places the minus before the digits', () {
      expect(c.format(-250), '-٢٥٠ ج.م');
    });

    test('zero is bare', () {
      expect(c.format(0), '٠ ج.م');
    });
  });

  test('locale constructor mirrors the static constants', () {
    expect(const AppCurrency(AppCurrencyLocale.ar).format(7), '٧ ج.م');
    expect(const AppCurrency(AppCurrencyLocale.en).format(7), 'EGP 7');
  });
}
