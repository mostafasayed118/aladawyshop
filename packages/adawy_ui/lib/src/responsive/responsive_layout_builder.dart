import 'package:flutter/material.dart';
import 'app_breakpoints.dart';

/// Builds against the [WindowSize] derived from the LOCAL width — at screen
/// level that equals the window width; inside a side panel it equals the
/// panel width, so nested layouts respond to the space they actually get.
///
/// Mobile-first fallbacks: tablet falls back to [mobile], desktop falls back
/// to [tablet] then [mobile]. At least one builder must be provided.
///
/// ```dart
/// ResponsiveLayoutBuilder(
///   mobile: (c) => StackedSpecs(),
///   tablet: (c) => TwoPane(image, specs),
/// )
/// ```
///
/// For fine-grained control pass [builder] instead — it receives the resolved
/// [WindowSize] (mutually exclusive with the three per-window builders).
class ResponsiveLayoutBuilder extends StatelessWidget {
  final WidgetBuilder? mobile;
  final WidgetBuilder? tablet;
  final WidgetBuilder? desktop;
  final Widget Function(BuildContext context, WindowSize size)? builder;

  const ResponsiveLayoutBuilder({
    super.key,
    this.mobile,
    this.tablet,
    this.desktop,
    this.builder,
  }) : assert(
          mobile != null || tablet != null || desktop != null || builder != null,
          'ResponsiveLayoutBuilder needs at least one builder',
        );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        assert(
          constraints.hasBoundedWidth,
          'ResponsiveLayoutBuilder needs a bounded width — it responds to the '
          'width it is given, not the window',
        );
        final size = AppBreakpoints.windowOf(constraints.maxWidth);
        final custom = builder;
        if (custom != null) return custom(context, size);
        WidgetBuilder? resolved;
        switch (size) {
          case WindowSize.mobile:
            resolved = mobile ?? tablet ?? desktop;
          case WindowSize.tablet:
            resolved = tablet ?? mobile ?? desktop;
          case WindowSize.desktop:
            resolved = desktop ?? tablet ?? mobile;
        }
        return resolved!(context);
      },
    );
  }
}
