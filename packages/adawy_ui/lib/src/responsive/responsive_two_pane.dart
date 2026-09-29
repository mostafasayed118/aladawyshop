import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';
import 'app_breakpoints.dart';
import 'responsive_layout_builder.dart';

/// The standard two-section layout:
/// mobile → stacked [Column] ([first] above [second]);
/// tablet/desktop → side-by-side [Row] weighted by [firstFlex]/[secondFlex].
///
/// Rows are RTL-safe automatically (first pane stays at the reading-edge).
///
/// ```dart
/// ResponsiveTwoPane(first: HeroShot(), second: StatsGrid(), firstFlex: 3, secondFlex: 2)
/// ```
class ResponsiveTwoPane extends StatelessWidget {
  final Widget first;
  final Widget second;

  /// Flex weights of the panes on tablet/desktop (Row `Expanded` flex).
  final int firstFlex;
  final int secondFlex;

  /// Gap between panes — vertical when stacked, horizontal when side-by-side.
  final double gap;
  final CrossAxisAlignment crossAxisAlignment;

  const ResponsiveTwoPane({
    super.key,
    required this.first,
    required this.second,
    this.firstFlex = 1,
    this.secondFlex = 1,
    this.gap = AppSpacing.lg,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  @override
  Widget build(BuildContext context) {
    return ResponsiveLayoutBuilder(
      builder: (context, size) {
        if (size == WindowSize.mobile) {
          return Column(
            crossAxisAlignment: crossAxisAlignment,
            children: [
              first,
              SizedBox(height: gap),
              second,
            ],
          );
        }
        return Row(
          crossAxisAlignment: crossAxisAlignment,
          children: [
            Expanded(flex: firstFlex, child: first),
            SizedBox(width: gap),
            Expanded(flex: secondFlex, child: second),
          ],
        );
      },
    );
  }
}
