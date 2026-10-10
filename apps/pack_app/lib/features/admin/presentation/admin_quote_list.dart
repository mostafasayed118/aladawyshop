import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../data/pack_admin_repository.dart';
import 'admin_quote_details.dart';

/// Mobile/tablet quote list (TASK T1 split): tap selects (tablet shows the
/// selection radio + side panel) or opens the details sheet (mobile — the
/// parent decides via [onSelect]).
///
/// DEDUP-B1: thin wrapper over the shared [AdminQuotesListView] — the pack
/// accessors are injected; zero behavior change.
class AdminQuoteList extends StatelessWidget {
  final List<PackAdminQuote> quotes;
  final PackAdminQuote? selected;

  /// Selection radio color — null on mobile (no visible selection state).
  final Color? selectedColor;
  final ValueChanged<PackAdminQuote> onSelect;

  const AdminQuoteList({
    super.key,
    required this.quotes,
    required this.selected,
    required this.onSelect,
    this.selectedColor,
  });

  @override
  Widget build(BuildContext context) {
    return AdminQuotesListView<PackAdminQuote>(
      quotes: quotes,
      selected: selected,
      selectedColor: selectedColor,
      onSelect: onSelect,
      referenceOf: (q) => q.reference,
      nameOf: (q) => q.fullName,
      dateTextOf: (q) => formatQuoteDate(q.createdAt),
    );
  }
}

/// Desktop table (TASK T1 split) — scannable columns, tap a row to load its
/// details in the side panel.
///
/// DEDUP-B1: thin wrapper over the shared [AdminQuotesTableView] — the
/// header labels are the pack getters and the product em-dash fallback
/// stays in the adapter; the lazy-viewport lesson (6.6) lives in the
/// shared table.
class AdminQuoteTable extends StatelessWidget {
  final List<PackAdminQuote> quotes;
  final PackAdminQuote? selected;
  final ValueChanged<PackAdminQuote> onSelect;

  const AdminQuoteTable({
    super.key,
    required this.quotes,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return AdminQuotesTableView<PackAdminQuote>(
      quotes: quotes,
      selected: selected,
      onSelect: onSelect,
      columnLabels: [
        str.packAdminColRef,
        str.packAdminColName,
        str.packAdminColProduct,
        str.packAdminColDate,
      ],
      cellsOf: (q) => [
        q.reference,
        q.fullName,
        q.product.isEmpty ? '—' : q.product,
        formatQuoteDate(q.createdAt),
      ],
    );
  }
}
