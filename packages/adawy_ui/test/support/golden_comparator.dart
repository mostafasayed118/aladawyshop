import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Shared cross-OS golden comparator (TEST-HYGIENE wave, owner-approved
/// waiver, this wave only).
///
/// Verbatim-moved from adawy_empty_state_test.dart /
/// adawy_error_retry_row_test.dart / large_text_goldens_test.dart:
/// goldens are authored on Windows while CI runs Linux  font
/// rasterization differs, so byte-identical pixels were never achievable
/// on CI. These goldens guard LAYOUT/overflow regressions, not pixel
/// identity: failures above the 2% pixel-diff tolerance stay loud and
/// print the actual diff rate.
class TolerantGoldenComparator extends LocalFileComparator {
  TolerantGoldenComparator(super.testFile);

  static const double maxDiffRate = 0.02;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (result.passed || result.diffPercent <= maxDiffRate) {
      return true;
    }
    final error =
        'Golden "$golden" diff rate '
        '${(result.diffPercent * 100).toStringAsFixed(4)}% exceeds the '
        '${maxDiffRate * 100}% cross-OS rasterization tolerance '
        '(GOLDEN-CI-FIX)  layout regression, inspect the failure diff.\n'
        '${await generateFailureOutput(result, golden, basedir)}';
    result.dispose();
    throw FlutterError(error);
  }
}

/// Thin alias preserving the existing per-file private name.
typedef TolerantGoldenComparatorAlias = TolerantGoldenComparator;
