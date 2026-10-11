import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Shared print widget-test viewport (TEST-HYGIENE wave, owner-approved
/// waiver, this wave only).
///
/// Verbatim-moved from catalog_test.dart / r2_submit_failure_test.dart /
/// print_builder_screen_test.dart: tall standard-width viewport (390x2100
/// logical) so lazy grids build and chip taps land where expected.
void useTallPrintView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1170, 6300);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
}

/// Thin alias preserving the existing per-file helper name.
void useTallView(WidgetTester tester) => useTallPrintView(tester);
