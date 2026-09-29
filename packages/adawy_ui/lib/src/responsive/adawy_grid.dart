import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';
import 'app_breakpoints.dart';

/// Resolves the column count for a grid at a given local width:
/// mobile → [mobileColumns], tablet → [tabletColumns] ?? [mobileColumns],
/// desktop → [desktopColumns] ?? [tabletColumns] ?? [mobileColumns].
int adawyGridColumns(
  double width, {
  required int mobileColumns,
  int? tabletColumns,
  int? desktopColumns,
}) {
  final size = AppBreakpoints.windowOf(width);
  return switch (size) {
    WindowSize.mobile => mobileColumns,
    WindowSize.tablet => tabletColumns ?? mobileColumns,
    WindowSize.desktop => desktopColumns ?? tabletColumns ?? mobileColumns,
  };
}

/// Shared grid delegate builder — both [AdawyGrid] and [AdawySliverGrid]
/// resolve columns from the width they are HANDED (LayoutBuilder), so a grid
/// inside a narrow sidebar still lays out for the sidebar, not the window.
SliverGridDelegate adawyGridDelegate(
  double width, {
  required int mobileColumns,
  int? tabletColumns,
  int? desktopColumns,
  required double childAspectRatio,
  double mainAxisSpacing = AppSpacing.sm,
  double crossAxisSpacing = AppSpacing.sm,
}) {
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: adawyGridColumns(
      width,
      mobileColumns: mobileColumns,
      tabletColumns: tabletColumns,
      desktopColumns: desktopColumns,
    ),
    mainAxisSpacing: mainAxisSpacing,
    crossAxisSpacing: crossAxisSpacing,
    childAspectRatio: childAspectRatio,
  );
}

/// Box grid whose columns stretch with the width (approved default 2/3/4 —
/// the Catalog row of the responsive standard). Eager children: prefer
/// [AdawySliverGrid] inside a `CustomScrollView`, and keep child lists short
/// (preview sections), where eagerness is the point.
///
/// ```dart
/// AdawyGrid(childAspectRatio: 0.78, children: [for (final p in items) ProductCard(p)])
/// ```
class AdawyGrid extends StatelessWidget {
  final List<Widget> children;
  final int mobileColumns;
  final int? tabletColumns;
  final int? desktopColumns;
  final double childAspectRatio;
  final double mainAxisSpacing;
  final double crossAxisSpacing;
  final EdgeInsetsGeometry? padding;
  final ScrollPhysics? physics;
  final bool shrinkWrap;

  const AdawyGrid({
    super.key,
    required this.children,
    this.mobileColumns = 2,
    this.tabletColumns,
    this.desktopColumns,
    required this.childAspectRatio,
    this.mainAxisSpacing = AppSpacing.sm,
    this.crossAxisSpacing = AppSpacing.sm,
    this.padding,
    this.physics,
    this.shrinkWrap = false,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        assert(constraints.hasBoundedWidth, 'AdawyGrid needs a bounded width');
        return GridView(
          padding: padding,
          physics: physics,
          shrinkWrap: shrinkWrap,
          gridDelegate: adawyGridDelegate(
            constraints.maxWidth,
            mobileColumns: mobileColumns,
            tabletColumns: tabletColumns,
            desktopColumns: desktopColumns,
            childAspectRatio: childAspectRatio,
            mainAxisSpacing: mainAxisSpacing,
            crossAxisSpacing: crossAxisSpacing,
          ),
          children: children,
        );
      },
    );
  }
}

/// Sliver twin of [AdawyGrid] for `CustomScrollView` bodies — same column
/// stretch, same defaults, lazy children.
class AdawySliverGrid extends StatelessWidget {
  final List<Widget> children;
  final int mobileColumns;
  final int? tabletColumns;
  final int? desktopColumns;
  final double childAspectRatio;
  final double mainAxisSpacing;
  final double crossAxisSpacing;
  final EdgeInsetsGeometry? padding;

  const AdawySliverGrid({
    super.key,
    required this.children,
    this.mobileColumns = 2,
    this.tabletColumns,
    this.desktopColumns,
    required this.childAspectRatio,
    this.mainAxisSpacing = AppSpacing.sm,
    this.crossAxisSpacing = AppSpacing.sm,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    // SliverLayoutBuilder, NOT LayoutBuilder — a sliver must stay a sliver
    // inside the viewport; crossAxisExtent is the local width.
    return SliverLayoutBuilder(
      builder: (context, sliverConstraints) {
        return SliverGrid(
          gridDelegate: adawyGridDelegate(
            sliverConstraints.crossAxisExtent,
            mobileColumns: mobileColumns,
            tabletColumns: tabletColumns,
            desktopColumns: desktopColumns,
            childAspectRatio: childAspectRatio,
            mainAxisSpacing: mainAxisSpacing,
            crossAxisSpacing: crossAxisSpacing,
          ),
          delegate: SliverChildListDelegate(children),
        );
      },
    );
  }
}

/// Wide-tier constraint (>= 1440): centers [child] and caps its width —
/// the ONLY thing the wide tier is allowed to do. Wrap a hero, a table or a
/// form instead of redesigning them for ultra-wide.
class AdawyContentWidth extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const AdawyContentWidth({
    super.key,
    required this.child,
    this.maxWidth = AppBreakpoints.wide,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
