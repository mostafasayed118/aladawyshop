import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// SW-2: the shared Egyptian-mobile rule  pure gate, no state. Valid arms
/// pin every operator lead + the prefixes/spaces handling; invalid arms pin
/// the old pack/print feed (`123456`), short/long shapes, wrong leads,
/// letters, and the null/empty gate contract.
void main() {
  group('isValidEgyptianPhone  valid shapes', () {
    test('010 lead', () {
      expect(isValidEgyptianPhone('01012345678'), isTrue);
    });
    test('011 lead', () {
      expect(isValidEgyptianPhone('01112345678'), isTrue);
    });
    test('012 lead', () {
      expect(isValidEgyptianPhone('01212345678'), isTrue);
    });
    test('015 lead', () {
      expect(isValidEgyptianPhone('01512345678'), isTrue);
    });
    test('+20 country prefix', () {
      expect(isValidEgyptianPhone('+201012345678'), isTrue);
    });
    test('00 country prefix', () {
      expect(isValidEgyptianPhone('00201012345678'), isTrue);
    });
    test('+20 prefix with spaces', () {
      expect(isValidEgyptianPhone('+20 1012345678'), isTrue);
    });
    test('00 prefix with dashes', () {
      expect(isValidEgyptianPhone('0020-101-2345-678'), isTrue);
    });
    test('surrounding whitespace is trimmed', () {
      expect(isValidEgyptianPhone('  01012345678  '), isTrue);
    });
  });

  group('isValidEgyptianPhone  gate contract (null/empty -> FALSE)', () {
    test('null is false', () {
      expect(isValidEgyptianPhone(null), isFalse);
    });
    test('empty string is false', () {
      expect(isValidEgyptianPhone(''), isFalse);
    });
    test('whitespace-only is false (strips to empty)', () {
      expect(isValidEgyptianPhone('   '), isFalse);
    });
  });

  group('isValidEgyptianPhone  invalid shapes', () {
    test('the old pack/print feed 123456', () {
      expect(isValidEgyptianPhone('123456'), isFalse);
    });
    test('too short (9 digits)', () {
      expect(isValidEgyptianPhone('0101234567'), isFalse);
    });
    test('too long (12 digits with 0 lead)', () {
      expect(isValidEgyptianPhone('010123456789'), isFalse);
    });
    test('wrong operator lead 019', () {
      expect(isValidEgyptianPhone('01912345678'), isFalse);
    });
    test('landline lead 02', () {
      expect(isValidEgyptianPhone('02112345678'), isFalse);
    });
    test('leading letters', () {
      expect(isValidEgyptianPhone('abc01012345'), isFalse);
    });
    test('embedded letter', () {
      expect(isValidEgyptianPhone('0101a234567'), isFalse);
    });
  });
}
