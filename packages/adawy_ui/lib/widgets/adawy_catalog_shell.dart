import 'package:flutter/material.dart';

import '../src/responsive/app_breakpoints.dart';
import 'adawy_scaffold.dart';

/// Shared catalog page shell (C-CATALOG-DEDUP, lifted from pack catalog —
/// the proven responsive structure adopted by pack/print/shop).
///
/// Owns the Scaffold and the approved responsive filter placements
/// (RESPONSIVE_STANDARD: drawer-vs-sidebar is a WINDOW decision):
///
/// - desktop — permanent sidebar: Row[SizedBox([sidebarWidth], [filters]),
///   VerticalDivider, Expanded([content])].
/// - tablet  — the SAME [filters] panel hosted in an endDrawer, plus a tune
///   IconButton appended to the app bar actions (Scaffold.of resolved from
///   a Builder context inside the Scaffold so the drawer opens from the
///   bar). The action is appended by rebuilding [AdawyAppBar] with title,
///   showBack and actions preserved; a non-AdawyAppBar [appBar] is passed
///   through untouched (no tune affordance).
/// - mobile  — body = [content] exactly. The shell renders [filters] ONLY
///   in the sidebar/drawer — the CALLER embeds the filters panel inline in
///   its content at the mobile placement (e.g. search + chips above the
///   grid).
class AdawyCatalogShell extends StatelessWidget {
  /// App bar for the owned Scaffold. When an [AdawyAppBar] is given and the
  /// window is tablet, the tune action is appended to its actions.
  final PreferredSizeWidget? appBar;

  /// The filters panel builder — the SAME panel widget used in all
  /// placements (sidebar at desktop, drawer at tablet).
  final WidgetBuilder filters;

  /// The catalog content (grid/shelf). Rendered as-is at mobile/tablet;
  /// inside the sidebar's Expanded at desktop.
  final Widget content;

  /// Tooltip for the tablet tune action (caller-owned localized string).
  final String tuneTooltip;

  /// Sidebar width at desktop (pack precedent: 280).
  final double sidebarWidth;

  const AdawyCatalogShell({
    super.key,
    this.appBar,
    required this.filters,
    required this.content,
    required this.tuneTooltip,
    this.sidebarWidth = 280,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Structural decision (drawer vs sidebar) is a WINDOW decision — the
    // content (grid/flow) re-resolves from its own local width below.
    final window = AppBreakpoints.windowOf(MediaQuery.sizeOf(context).width);
    final sidebar = window == WindowSize.desktop;
    final drawer = window == WindowSize.tablet;
    return Scaffold(
      appBar: drawer ? _withTuneAction(appBar) : appBar,
      endDrawer: drawer
          ? Drawer(
              child: SafeArea(child: Builder(builder: filters)),
            )
          : null,
      body: sidebar
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: sidebarWidth,
                  child: Builder(builder: filters),
                ),
                VerticalDivider(width: 1, color: scheme.outlineVariant),
                Expanded(child: content),
              ],
            )
          : content,
    );
  }

  /// Tablet tune affordance: a copy of the caller's [AdawyAppBar] with the
  /// tune IconButton appended to its actions.
  PreferredSizeWidget? _withTuneAction(PreferredSizeWidget? appBar) {
    if (appBar == null) return null;
    if (appBar is! AdawyAppBar) return appBar;
    return AdawyAppBar(
      title: appBar.title,
      showBack: appBar.showBack,
      actions: [
        ...?appBar.actions,
        Builder(
          builder: (drawerContext) => IconButton(
            tooltip: tuneTooltip,
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => Scaffold.of(drawerContext).openEndDrawer(),
          ),
        ),
      ],
    );
  }
}
