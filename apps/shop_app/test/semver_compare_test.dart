import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/version/app_version.dart';
import 'package:shop_app/features/version/domain/semver_compare.dart';

/// TIPS-4: the PURE semver comparer  exhaustive rules gate (dot-split
/// numeric compare, missing segments = 0, `+` build metadata ignored,
/// invalid input degrades to the 0.0.0 side, leading zeros numeric).
void main() {
  group('compareSemver  ordering', () {
    test('older / equal / newer across the patch axis', () {
      expect(compareSemver('1.0.0', '1.0.1'), -1);
      expect(compareSemver('1.0.1', '1.0.0'), 1);
      expect(compareSemver('1.0.0', '1.0.0'), 0);
    });

    test('minor axis: 1.2 vs 1.10 is NUMERIC, not lexicographic', () {
      expect(compareSemver('1.2', '1.10'), -1);
      expect(compareSemver('1.10', '1.2'), 1);
      // The lexicographic trap ('10' < '2' as strings) must not appear.
      expect(compareSemver('10.0.0', '9.0.0'), 1);
    });

    test('major axis dominates', () {
      expect(compareSemver('2.0.0', '1.9.9'), 1);
      expect(compareSemver('0.9.9', '1.0.0'), -1);
    });

    test('missing segments read as zero: 1.2 == 1.2.0, 1 == 1.0.0', () {
      expect(compareSemver('1.2', '1.2.0'), 0);
      expect(compareSemver('1.2.0', '1.2'), 0);
      expect(compareSemver('1', '1.0.0'), 0);
      expect(compareSemver('1.0', '1.0.0.0.0'), 0);
      expect(compareSemver('1.2', '1.2.1'), -1);
    });
  });

  group('compareSemver  build metadata', () {
    test('`+...` is ignored on both sides: 1.0.0 == 1.0.0+1', () {
      expect(compareSemver('1.0.0', '1.0.0+1'), 0);
      expect(compareSemver('1.0.0+1', '1.0.0'), 0);
      expect(compareSemver('1.0.0+20261011', '1.0.0+7'), 0);
      // Metadata never rescues an older core.
      expect(compareSemver('1.0.0+2', '1.0.1'), -1);
    });
  });

  group('compareSemver  leading zeros + formatting', () {
    test('leading zeros are numeric', () {
      expect(compareSemver('01.02.03', '1.2.3'), 0);
      expect(compareSemver('01.0.0', '1.0.0'), 0);
      expect(compareSemver('01.0.0', '1.0.1'), -1);
    });

    test('surrounding whitespace is trimmed', () {
      expect(compareSemver(' 1.2.3 ', '1.2.3'), 0);
      expect(compareSemver('\t1.2.4\n', '1.2.3'), 1);
    });
  });

  group('compareSemver  invalid input degrades to the 0.0.0 side', () {
    test('junk compares as 0.0.0 (never throws)', () {
      expect(compareSemver('abc', '1.0.0'), -1);
      expect(compareSemver('1.0.0', 'abc'), 1);
      expect(compareSemver('junk', 'also-junk'), 0);
    });

    test('partially invalid is WHOLLY invalid (whole side -> 0.0.0)', () {
      // '1.x' parses nowhere near [1,0,0]  the disclosed whole-side rule.
      expect(compareSemver('1.x', '0.5.0'), -1);
      expect(compareSemver('0.5.0', '1.x'), 1);
    });

    test('empty and negative are invalid too', () {
      expect(compareSemver('', '1.0.0'), -1);
      expect(compareSemver('-1.0.0', '0.0.1'), -1);
      expect(compareSemver('1.2.', '1.2.0'), -1, reason: 'trailing dot');
    });
  });

  group('kShopAppVersion', () {
    // "Parses as valid semver", purely: the constant must behave EXACTLY
    // like the literal '1.0.0' against neighbours on both sides  junk
    // (0.0.0-side) cannot pass the third assertion.
    test('parses to exactly 1.0.0 (mirrors pubspec version: 1.0.0+1)', () {
      expect(compareSemver(kShopAppVersion, '1.0.0'), 0);
      expect(compareSemver(kShopAppVersion, '1.0.1'), -1);
      expect(compareSemver(kShopAppVersion, '0.9.9'), 1);
    });
  });
}
