import 'package:flutter/widgets.dart';

/// The branch surface of an IndexedStack-style navigation shell: a shell
/// wraps its branch container with this, carrying the currently shown
/// branch index. Descendants with expensive idle work that only makes
/// sense on-screen (auto-scrolling marquee drivers) pause when their own
/// branch index stops matching and resume when it matches again.
///
/// Default-safety: NO scope above a widget = "always active" — today's
/// behavior, so non-shell surfaces and existing test harnesses are
/// untouched (maybeOf returns null and any gating that reads it idles).
class ActiveBranchScope extends InheritedWidget {
  const ActiveBranchScope({
    super.key,
    required this.activeBranchIndex,
    required super.child,
  });

  /// The currently visible branch index, as the shell's bottom nav already
  /// knows it. The container never shows more than one branch; the other
  /// branches stay mounted (kept tab state) but hidden.
  final int activeBranchIndex;

  /// The active branch index above [context], or null when no scope is
  /// present ("always active"). Registers a dependency, so the caller's
  /// didChangeDependencies re-runs on every branch switch — including on
  /// branches IndexedStack keeps mounted but hides.
  static int? maybeOf(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<ActiveBranchScope>();
    return scope?.activeBranchIndex;
  }

  @override
  bool updateShouldNotify(ActiveBranchScope oldWidget) =>
      activeBranchIndex != oldWidget.activeBranchIndex;
}
