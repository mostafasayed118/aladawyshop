import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Shared pack widget-test viewport (TEST-HYGIENE wave, owner-approved
/// waiver, this wave only).
///
/// Verbatim-moved from catalog_test.dart / bag_builder_test.dart: tall
/// standard-width viewport (390x2100 logical) so lazy grids build.
void useTallPackView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1170, 6300);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
}

/// Thin alias preserving the existing per-file helper name.
void useTallView(WidgetTester tester) => useTallPackView(tester);
