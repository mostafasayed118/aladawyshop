import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:print_app/app.dart';

/// R3 test session: the home preview strip is a FIXED-HEIGHT (180px)
/// horizontal ListView whose text scale CLAMPS at 1.4 (the R3 a11y pass) —
/// large-type users get partial scaling without the card column
/// overflowing. This pins both halves of that contract at a 2.0 user scale.
void main() {
  testWidgets('home preview strip: no overflow at textScale 2.0 (clamp 1.4)', (
    t,
  ) async {
    t.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(const PrintApp());
    await t.pump(const Duration(milliseconds: 500));

    // The page survives a 2.0 user scale with ZERO overflow exceptions
    // (the framework escalates any RenderFlex overflow to a test failure).
    expect(t.takeException(), isNull);

    // The strip still renders its teaser cards…
    expect(find.byType(GlassCard), findsWidgets);
    // …and the clamp holds INSIDE the strip: a 1-logical-px em measures
    // exactly 1.4 there, while the page-level scale stays 2.0.
    final stripText = find.descendant(
      of: find.byType(GlassCard),
      matching: find.byType(Text),
    );
    final stripContext = t.element(stripText.first);
    expect(MediaQuery.textScalerOf(stripContext).scale(1), 1.4);
    final pageContext = t.element(find.textContaining('').first);
    expect(MediaQuery.textScalerOf(pageContext).scale(1), 2.0);
  });
}
