import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../data/print_admin_repository.dart';

String _two(int v) => v.toString().padLeft(2, '0');

/// `yyyy-MM-dd HH:mm` (local) — one formatter for the list, the table and
/// the detail views.
String formatQuoteDate(int epochMs) {
  final d = DateTime.fromMillisecondsSinceEpoch(epochMs);
  return '${d.year}-${_two(d.month)}-${_two(d.day)} ${_two(d.hour)}:${_two(d.minute)}';
}

/// The quote detail rows — shared by the mobile bottom sheet and the
/// tablet/desktop side panel.
List<Widget> quoteDetailChildren(
  PrintAdminQuote q,
  AppStrings str,
  TextTheme tt,
  ColorScheme scheme,
) {
  return [
    Text(
      str.printAdminDetails,
      style: tt.titleSmall?.copyWith(color: scheme.onSurfaceVariant),
    ),
    const SizedBox(height: 4),
    Text(
      q.reference,
      style: tt.titleLarge?.copyWith(fontWeight: FontWeight.bold),
    ),
    const SizedBox(height: 4),
    Text(formatQuoteDate(q.createdAt), style: tt.bodySmall),
    const SizedBox(height: 16),
    Text(
      str.printAdminSpecSection,
      style: tt.titleSmall?.copyWith(fontWeight: FontWeight.bold),
    ),
    const SizedBox(height: 8),
    AdawyAdminDetailRow(
      label: str.printSpecPaper,
      value: q.paper.isEmpty ? null : q.paper,
    ),
    AdawyAdminDetailRow(
      label: str.printStepSize,
      value: q.size.isEmpty ? null : q.size,
    ),
    AdawyAdminDetailRow(
      label: str.printCustomSizeLabel,
      value: q.customSize.isEmpty ? null : q.customSize,
    ),
    AdawyAdminDetailRow(
      label: str.printSpecFinish,
      value: q.finish.isEmpty ? null : q.finish,
    ),
    AdawyAdminDetailRow(
      label: str.printStepQuantity,
      value: q.quantity.isEmpty ? null : q.quantity,
    ),
    AdawyAdminDetailRow(
      label: str.printBuilderFrom,
      value: q.fromProduct.isEmpty ? str.printAdminNoProduct : q.fromProduct,
    ),
    const SizedBox(height: 16),
    Text(
      str.printAdminContactSection,
      style: tt.titleSmall?.copyWith(fontWeight: FontWeight.bold),
    ),
    const SizedBox(height: 8),
    AdawyAdminDetailRow(label: str.printFieldFirstName, value: q.firstName),
    AdawyAdminDetailRow(label: str.printFieldLastName, value: q.lastName),
    AdawyAdminDetailRow(
      label: str.printFieldCompany,
      value: q.company.isEmpty ? null : q.company,
    ),
    AdawyAdminDetailRow(label: str.printFieldEmail, value: q.email),
    AdawyAdminDetailRow(label: str.printFieldPhone, value: q.phone),
    AdawyAdminDetailRow(
      label: str.printFieldNotes,
      value: q.notes.isEmpty ? null : q.notes,
    ),
  ];
}

/// Tablet/desktop details side panel — same content as the mobile sheet.
class PrintAdminQuoteDetailsPanel extends StatelessWidget {
  final PrintAdminQuote? quote;
  final AppStrings str;
  final ValueChanged<String> onCopy;

  const PrintAdminQuoteDetailsPanel({
    super.key,
    required this.quote,
    required this.str,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final q = quote;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    if (q == null) {
      return Center(
        child: Text(
          str.printAdminEmpty,
          style: tt.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
      );
    }
    return Container(
      color: scheme.surfaceContainerLowest,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...quoteDetailChildren(q, str, tt, scheme),
              const SizedBox(height: 16),
              PrintAdminQuoteCopyActions(quote: q, str: str, onCopy: onCopy),
            ],
          ),
        ),
      ),
    );
  }
}

/// Copy phone/email actions — shared by the mobile bottom sheet and the
/// side panel.
class PrintAdminQuoteCopyActions extends StatelessWidget {
  final PrintAdminQuote quote;
  final AppStrings str;
  final ValueChanged<String> onCopy;

  const PrintAdminQuoteCopyActions({
    super.key,
    required this.quote,
    required this.str,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => onCopy(quote.phone),
            icon: const Icon(Icons.phone_rounded, size: 18),
            label: Text(str.printAdminCopyPhone),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => onCopy(quote.email),
            icon: const Icon(Icons.alternate_email_rounded, size: 18),
            label: Text(str.printAdminCopyEmail),
          ),
        ),
      ],
    );
  }
}

/// One desktop-table row so row selection rebuilds only the tapped +
/// untapped rows instead of the whole 100-row column (pack 6.6 lesson).
class PrintAdminQuoteRow extends StatelessWidget {
  final PrintAdminQuote quote;
  final bool selected;
  final String date;
  final VoidCallback onTap;
  const PrintAdminQuoteRow({
    super.key,
    required this.quote,
    required this.selected,
    required this.date,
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
                  quote.reference,
                  style: tt.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                flex: 4,
                child: Text(quote.fullName, style: tt.bodyMedium),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  quote.fromProduct.isEmpty ? '—' : quote.fromProduct,
                  style: tt.bodyMedium,
                ),
              ),
              Expanded(flex: 3, child: Text(date, style: tt.bodySmall)),
            ],
          ),
        ),
      ),
    );
  }
}
