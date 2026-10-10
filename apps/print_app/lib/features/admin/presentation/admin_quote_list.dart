import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../data/print_admin_repository.dart';
import 'admin_quote_details.dart';

/// Mobile/tablet quote list: tap selects (tablet shows the selection radio
/// + side panel) or opens the details sheet (mobile — the parent decides
/// via [onSelect]).
///
/// DEDUP-B1: thin wrapper over the shared [AdminQuotesListView] — the
/// print accessors are injected; zero behavior change.
class PrintAdminQuoteList extends StatelessWidget {
  final List<PrintAdminQuote> quotes;
  final PrintAdminQuote? selected;

  /// Selection radio color — null on mobile (no visible selection state).
  final Color? selectedColor;
  final ValueChanged<PrintAdminQuote> onSelect;

  const PrintAdminQuoteList({
    super.key,
    required this.quotes,
    required this.selected,
    required this.onSelect,
    this.selectedColor,
  });

  @override
  Widget build(BuildContext context) {
    return AdminQuotesListView<PrintAdminQuote>(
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

/// Desktop table — scannable columns, tap a row to load its details in the
/// side panel.
///
/// DEDUP-B1: thin wrapper over the shared [AdminQuotesTableView] — the
/// header labels are the print getters and the product em-dash fallback
/// stays in the adapter; the lazy-viewport lesson (6.6) lives in the
/// shared table.
class PrintAdminQuoteTable extends StatelessWidget {
  final List<PrintAdminQuote> quotes;
  final PrintAdminQuote? selected;
  final ValueChanged<PrintAdminQuote> onSelect;

  const PrintAdminQuoteTable({
    super.key,
    required this.quotes,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return AdminQuotesTableView<PrintAdminQuote>(
      quotes: quotes,
      selected: selected,
      onSelect: onSelect,
      columnLabels: [
        str.printAdminColRef,
        str.printAdminColName,
        str.printAdminColProduct,
        str.printAdminColDate,
      ],
      cellsOf: (q) => [
        q.reference,
        q.fullName,
        q.fromProduct.isEmpty ? '—' : q.fromProduct,
        formatQuoteDate(q.createdAt),
      ],
    );
  }
}
