import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CompanyConfig', () {
    test('accepts a lowercase slug', () {
      expect(CompanyConfig('supplies').companyId, 'supplies');
      expect(CompanyConfig('adawy-supplies-01').companyId, 'adawy-supplies-01');
    });

    test('rejects empty id', () {
      expect(() => CompanyConfig(''), throwsArgumentError);
    });

    test('rejects uppercase, spaces, and symbols', () {
      expect(() => CompanyConfig('Supplies'), throwsArgumentError);
      expect(() => CompanyConfig('sup plies'), throwsArgumentError);
      expect(() => CompanyConfig('supplies!'), throwsArgumentError);
      expect(() => CompanyConfig('-supplies'), throwsArgumentError);
      expect(() => CompanyConfig('supplies-'), throwsArgumentError);
    });

    test('exposes the tenant header name', () {
      expect(CompanyConfig.headerName, 'X-Company-ID');
    });
  });
}
