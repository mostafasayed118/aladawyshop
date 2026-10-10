import 'package:flutter/material.dart';

import 'glass_card.dart';

String _two(int v) => v.toString().padLeft(2, '0');

/// `yyyy-MM-dd HH:mm` (local) — the admin quote timestamp formatter shared
/// by the list cards, the desktop table and the details header.
///
/// Provenance (DEDUP-B1 2026-10-10): extracted byte-identical from the
/// pack/print admin clones (`formatQuoteDate`); the apps keep their public
/// `formatQuoteDate` name as a one-line delegate. Satisfies governance
/// §4.1 — a package in `packages/` must serve >= 2 apps.
String formatAdminTimestamp(int epochMs) {
  final d = DateTime.fromMillisecondsSinceEpoch(epochMs);
  return '${d.year}-${_two(d.month)}-${_two(d.day)} ${_two(d.hour)}:${_two(d.minute)}';
}

/// Mobile/tablet admin quote list: tap selects (tablet shows the selection
/// radio + side panel) or opens the details sheet (mobile — the parent
/// decides via [onSelect]).
///
/// Provenance (DEDUP-B1 2026-10-10): extracted from the byte-identical
/// pack/print admin clones (`AdminQuoteList`/`PrintAdminQuoteList`).
/// Strings stay caller-owned (HARD RULE 1) — the row content is read
/// through the injected accessors, so no app type appears in this API.
class AdminQuotesListView<T> extends StatelessWidget {
  final List<T> quotes;
  final T? selected;

  /// Selection radio color — null on mobile (no visible selection state).
  final Color? selectedColor;
  final ValueChanged<T> onSelect;

  /// Row accessors — injected by the app wrapper.
  final String Function(T) referenceOf;
  final String Function(T) nameOf;
  final String Function(T) dateTextOf;

  const AdminQuotesListView({
    super.key,
    required this.quotes,
    required this.selected,
    required this.onSelect,
    this.selectedColor,
    required this.referenceOf,
    required this.nameOf,
    required this.dateTextOf,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: quotes.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final q = quotes[i];
        return GlassCard(
          onTap: () => onSelect(q),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              if (selectedColor != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: Icon(
                    q == selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 18,
                    color: q == selected
                        ? selectedColor
                        : scheme.onSurfaceVariant,
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      referenceOf(q),
                      style: tt.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(nameOf(q), style: tt.bodySmall),
                  ],
                ),
              ),
              Text(dateTextOf(q), style: tt.bodySmall),
            ],
          ),
        );
      },
    );
  }
}

/// Desktop admin quote table — scannable columns, tap a row to load its
/// details in the side panel.
///
/// Provenance (DEDUP-B1 2026-10-10): extracted from the byte-identical
/// pack/print admin clones (`AdminQuoteTable`/`PrintAdminQuoteTable`).
/// The extracted shape is the pack/print table as-is: FOUR columns with
/// fixed 3/4/2/3 flexes; cell 0 renders emphasized (titleSmall bold),
/// cells 1–2 body, cell 3 muted (bodySmall). [columnLabels] and [cellsOf]
/// carry the caller's labels/data in that left-to-right order.
///
/// Laziness (pack 6.6 lesson): the viewport (bounded by the Scaffold body)
/// builds only the visible rows — no SingleChildScrollView up front.
class AdminQuotesTableView<T> extends StatelessWidget {
  final List<T> quotes;
  final T? selected;
  final ValueChanged<T> onSelect;

  /// Header labels, left-to-right (ref / name / product / date in both
  /// current callers); must carry exactly 4 entries.
  final List<String> columnLabels;

  /// Per-row display cells, same left-to-right order as [columnLabels]
  /// (exactly 4). Values are FINAL display strings — empty-value fallbacks
  /// (e.g. the em-dash product placeholder) are the caller's shaping.
  final List<String> Function(T) cellsOf;

  const AdminQuotesTableView({
    super.key,
    required this.quotes,
    required this.selected,
    required this.onSelect,
    required this.columnLabels,
    required this.cellsOf,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final headerStyle = tt.labelMedium!.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(columnLabels[0], style: headerStyle),
                ),
                Expanded(
                  flex: 4,
                  child: Text(columnLabels[1], style: headerStyle),
                ),
                Expanded(
                  flex: 2,
                  child: Text(columnLabels[2], style: headerStyle),
                ),
                Expanded(
                  flex: 3,
                  child: Text(columnLabels[3], style: headerStyle),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: quotes.length,
              itemBuilder: (context, i) {
                final q = quotes[i];
                return AdminQuotesRow(
                  cells: cellsOf(q),
                  selected: q == selected,
                  onTap: () => onSelect(q),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// One desktop-table row. Split out (pack 6.6) so row selection rebuilds
/// only the tapped + untapped rows instead of the whole 100-row column.
///
/// Provenance (DEDUP-B1 2026-10-10): extracted from the byte-identical
/// pack/print clones (`AdminQuoteRow`/`PrintAdminQuoteRow`); [cells] are
/// final display strings in the table's left-to-right column order.
class AdminQuotesRow extends StatelessWidget {
  final List<String> cells;
  final bool selected;
  final VoidCallback onTap;

  const AdminQuotesRow({
    super.key,
    required this.cells,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return RepaintBoundary(
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? scheme.surfaceContainerHighest : scheme.surface,
            border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  cells[0],
                  style: tt.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(flex: 4, child: Text(cells[1], style: tt.bodyMedium)),
              Expanded(flex: 2, child: Text(cells[2], style: tt.bodyMedium)),
              Expanded(flex: 3, child: Text(cells[3], style: tt.bodySmall)),
            ],
          ),
        ),
      ),
    );
  }
}
