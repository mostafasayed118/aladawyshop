import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../data/print_admin_repository.dart';
import 'admin_quote_details.dart';

/// Mobile/tablet quote list: tap selects (tablet shows the selection radio
/// + side panel) or opens the details sheet (mobile — the parent decides
/// via [onSelect]).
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
                      q.reference,
                      style: tt.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(q.fullName, style: tt.bodySmall),
                  ],
                ),
              ),
              Text(formatQuoteDate(q.createdAt), style: tt.bodySmall),
            ],
          ),
        );
      },
    );
  }
}

/// Desktop table — scannable columns, tap a row to load its details in the
/// side panel.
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
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final headerStyle = tt.labelMedium!.copyWith(
      color: scheme.onSurfaceVariant,
    );
    // Truly lazy — the viewport (bounded by the Scaffold body) builds only
    // visible rows (pack 6.6 lesson).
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
                  child: Text(str.printAdminColRef, style: headerStyle),
                ),
                Expanded(
                  flex: 4,
                  child: Text(str.printAdminColName, style: headerStyle),
                ),
                Expanded(
                  flex: 2,
                  child: Text(str.printAdminColProduct, style: headerStyle),
                ),
                Expanded(
                  flex: 3,
                  child: Text(str.printAdminColDate, style: headerStyle),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: quotes.length,
              itemBuilder: (context, i) {
                final q = quotes[i];
                return PrintAdminQuoteRow(
                  quote: q,
                  selected: q == selected,
                  date: formatQuoteDate(q.createdAt),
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
