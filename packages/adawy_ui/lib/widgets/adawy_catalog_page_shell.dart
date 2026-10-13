import 'dart:async';

import 'package:flutter/material.dart';

import '../src/responsive/app_breakpoints.dart';
import '../src/responsive/adawy_grid.dart';
import 'adawy_catalog_shell.dart';
import 'adawy_empty_state.dart';

/// Shared catalog page body (REUSE-W2 A4): the structurally identical
/// page the pack and print apps build inside [AdawyCatalogShell] — search
/// field + category chips row (inline on mobile, sidebar/drawer panel
/// above) + results grid with the empty-state CTA, plus the window
/// decision of where the panel rides.
///
/// The shell is deliberately FREE of bloc: adawy_ui does not depend on
/// flutter_bloc, so the caller stays the single bloc owner — it subscribes
/// (BlocBuilder) and passes the current [selectedCategory] / [results]
/// plus cubit-bound callbacks ([onSearch], [onCategorySelected],
/// [onClear]). Only types, enum members, localized strings and the item
/// card ([itemBuilder]) vary per app.
///
/// Search keystrokes inside the panel are debounced 250ms (the field
/// updates live; the callback fires once after typing settles — the pack
/// TASK 34-P3 wiring both pages carried).
class AdawyCatalogPageShell<T, K> extends StatelessWidget {
  /// Passed through to [AdawyCatalogShell] (AdawyAppBar + tablet tune
  /// action placement).
  final PreferredSizeWidget? appBar;

  /// Tooltip for the tablet tune action (caller-owned localized string).
  final String tuneTooltip;

  /// Search field hint (caller-owned localized string).
  final String searchHint;

  /// Category chips in display order; the first entry conventionally maps
  /// `null` ("All") to its label. [K] is the app's category enum.
  final Map<K?, String> chips;

  /// The active category filter from the caller's catalog state
  /// (`null` = All).
  final K? selectedCategory;

  /// The visible results from the caller's catalog state.
  final List<T> results;

  /// Empty-state title (caller-owned localized string).
  final String emptyTitle;

  /// Empty-state CTA label (caller-owned localized string).
  final String emptyActionLabel;

  /// Fires once per settled search text (250ms after the last keystroke).
  final ValueChanged<String> onSearch;

  /// Fires when a chip is selected/deselected (the chip's category or
  /// `null` for All).
  final ValueChanged<K?> onCategorySelected;

  /// Fires from the empty-state CTA (clears the active search/category).
  final VoidCallback onClear;

  /// Builds one product card for the grid (the app's own card widget).
  final Widget Function(BuildContext context, T item) itemBuilder;

  /// Sidebar width at desktop (pack precedent: 280).
  final double sidebarWidth;

  const AdawyCatalogPageShell({
    super.key,
    this.appBar,
    required this.tuneTooltip,
    required this.searchHint,
    required this.chips,
    required this.selectedCategory,
    required this.results,
    required this.emptyTitle,
    required this.emptyActionLabel,
    required this.onSearch,
    required this.onCategorySelected,
    required this.onClear,
    required this.itemBuilder,
    this.sidebarWidth = 280,
  });

  @override
  Widget build(BuildContext context) {
    // Structural decision (panel placement) is a WINDOW decision  the
    // grid itself re-resolves from its local width below.
    final window = AppBreakpoints.windowOf(MediaQuery.sizeOf(context).width);
    final desktop = window == WindowSize.desktop;
    return AdawyCatalogShell(
      appBar: appBar,
      tuneTooltip: tuneTooltip,
      sidebarWidth: sidebarWidth,
      filters: (_) => _CatalogFiltersPanel<K>(
        inPanel: true,
        searchHint: searchHint,
        chips: chips,
        selectedCategory: selectedCategory,
        onSearch: onSearch,
        onCategorySelected: onCategorySelected,
      ),
      content: desktop
          ? _CatalogResultsGrid<T>(
              results: results,
              emptyTitle: emptyTitle,
              emptyActionLabel: emptyActionLabel,
              onClear: onClear,
              itemBuilder: itemBuilder,
            )
          : Column(
              children: [
                _CatalogFiltersPanel<K>(
                  inPanel: false,
                  searchHint: searchHint,
                  chips: chips,
                  selectedCategory: selectedCategory,
                  onSearch: onSearch,
                  onCategorySelected: onCategorySelected,
                ),
                Expanded(
                  child: _CatalogResultsGrid<T>(
                    results: results,
                    emptyTitle: emptyTitle,
                    emptyActionLabel: emptyActionLabel,
                    onClear: onClear,
                    itemBuilder: itemBuilder,
                  ),
                ),
              ],
            ),
    );
  }
}

/// Search field + category chips  shared by the inline (mobile), drawer
/// (tablet) and sidebar (desktop) placements. The panel padding follows
/// the placement ([inPanel] = sidebar/drawer surface).
class _CatalogFiltersPanel<K> extends StatefulWidget {
  final bool inPanel;
  final String searchHint;
  final Map<K?, String> chips;
  final K? selectedCategory;
  final ValueChanged<String> onSearch;
  final ValueChanged<K?> onCategorySelected;

  const _CatalogFiltersPanel({
    required this.inPanel,
    required this.searchHint,
    required this.chips,
    required this.selectedCategory,
    required this.onSearch,
    required this.onCategorySelected,
  });

  @override
  State<_CatalogFiltersPanel<K>> createState() =>
      _CatalogFiltersPanelState<K>();
}

class _CatalogFiltersPanelState<K> extends State<_CatalogFiltersPanel<K>> {
  // Same coalescing semantics as adawy_core's Debouncer (250ms, run
  // cancels the pending timer first, dispose cancels at teardown); the
  // private copy keeps adawy_ui free of a core dependency.
  static const _debounceDelay = Duration(milliseconds: 250);
  Timer? _searchDebounce;

  void _onSearchChanged(String q) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(_debounceDelay, () => widget.onSearch(q));
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final padding = widget.inPanel
        ? const EdgeInsets.all(16)
        : const EdgeInsets.fromLTRB(16, 12, 16, 4);
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: widget.searchHint,
              prefixIcon: const Icon(Icons.search_rounded),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(
              top: widget.inPanel ? 12 : 10,
              bottom: widget.inPanel ? 0 : 4,
            ),
            child: Wrap(
              spacing: 8,
              children: [
                for (final entry in widget.chips.entries)
                  FilterChip(
                    selected: widget.selectedCategory == entry.key,
                    label: Text(entry.value),
                    showCheckmark: false,
                    onSelected: (_) => widget.onCategorySelected(entry.key),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Product grid: 2 / 3 / 4 columns stretching with the LOCAL width (on
/// desktop the sidebar already took its share  the grid responds to the
/// space it actually gets). Empty results render the shared empty state
/// with the caller's CTA.
class _CatalogResultsGrid<T> extends StatelessWidget {
  final List<T> results;
  final String emptyTitle;
  final String emptyActionLabel;
  final VoidCallback onClear;
  final Widget Function(BuildContext context, T item) itemBuilder;

  const _CatalogResultsGrid({
    required this.results,
    required this.emptyTitle,
    required this.emptyActionLabel,
    required this.onClear,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) {
    if (results.isEmpty) {
      return AdawyEmptyState(
        title: emptyTitle,
        icon: Icons.search_off_rounded,
        actionLabel: emptyActionLabel,
        onAction: onClear,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: adawyGridDelegate(
          constraints.maxWidth,
          mobileColumns: 2,
          tabletColumns: 3,
          desktopColumns: 4,
          childAspectRatio: 0.78,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
        ),
        itemCount: results.length,
        itemBuilder: (_, i) => itemBuilder(context, results[i]),
      ),
    );
  }
}
