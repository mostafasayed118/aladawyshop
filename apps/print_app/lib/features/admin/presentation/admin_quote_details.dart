import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../data/print_admin_repository.dart';

/// `yyyy-MM-dd HH:mm` (local) — one formatter for the list, the table and
/// the detail views.
/// DEDUP-B1: the implementation is the shared [formatAdminTimestamp]; this
/// public name stays for the local importers.
String formatQuoteDate(int epochMs) => formatAdminTimestamp(epochMs);

/// The quote detail rows — shared by the mobile bottom sheet and the
/// tablet/desktop side panel.
///
/// DEDUP-B1: the column scaffolding (header/reference/date + titled
/// sections) is the shared [adminQuoteDetailChildren]; only the PRINT spec
/// rows (paper/customSize/...) and labels remain here.
List<Widget> quoteDetailChildren(
  PrintAdminQuote q,
  AppStrings str,
  TextTheme tt,
  ColorScheme scheme,
) {
  return adminQuoteDetailChildren(
    tt: tt,
    scheme: scheme,
    title: str.printAdminDetails,
    reference: q.reference,
    dateText: formatQuoteDate(q.createdAt),
    sections: _quoteDetailSections(q, str),
  );
}

List<AdminDetailSection> _quoteDetailSections(
  PrintAdminQuote q,
  AppStrings str,
) => [
  AdminDetailSection(
    title: str.printAdminSpecSection,
    rows: [
      (label: str.printSpecPaper, value: q.paper.isEmpty ? null : q.paper),
      (label: str.printStepSize, value: q.size.isEmpty ? null : q.size),
      (
        label: str.printCustomSizeLabel,
        value: q.customSize.isEmpty ? null : q.customSize,
      ),
      (label: str.printSpecFinish, value: q.finish.isEmpty ? null : q.finish),
      (
        label: str.printStepQuantity,
        value: q.quantity.isEmpty ? null : q.quantity,
      ),
      (
        label: str.printBuilderFrom,
        value: q.fromProduct.isEmpty ? str.printAdminNoProduct : q.fromProduct,
      ),
    ],
  ),
  AdminDetailSection(
    title: str.printAdminContactSection,
    rows: [
      (label: str.printFieldFirstName, value: q.firstName),
      (label: str.printFieldLastName, value: q.lastName),
      (
        label: str.printFieldCompany,
        value: q.company.isEmpty ? null : q.company,
      ),
      (label: str.printFieldEmail, value: q.email),
      (label: str.printFieldPhone, value: q.phone),
      (label: str.printFieldNotes, value: q.notes.isEmpty ? null : q.notes),
    ],
  ),
];

/// Tablet/desktop details side panel — same content as the mobile sheet.
///
/// DEDUP-B1: thin wrapper over the shared [AdminQuoteDetailsView] — the
/// scaffold, empty state and footer actions moved to the kit; the print
/// spec rows stay in [_quoteDetailSections].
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
    return AdminQuoteDetailsView<PrintAdminQuote>(
      quote: quote,
      emptyText: str.printAdminEmpty,
      title: str.printAdminDetails,
      referenceOf: (q) => q.reference,
      dateTextOf: (q) => formatQuoteDate(q.createdAt),
      sectionsOf: (q) => _quoteDetailSections(q, str),
      actionsOf: (q) =>
          PrintAdminQuoteCopyActions(quote: q, str: str, onCopy: onCopy),
    );
  }
}

/// Copy phone/email actions — shared by the mobile bottom sheet and the
/// side panel.
///
/// DEDUP-B1: thin wrapper over the shared [AdminCopyActions] (labels +
/// values injected).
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
    return AdminCopyActions(
      phoneValue: quote.phone,
      emailValue: quote.email,
      phoneLabel: str.printAdminCopyPhone,
      emailLabel: str.printAdminCopyEmail,
      onCopy: onCopy,
    );
  }
}

/// One desktop-table row so row selection rebuilds only the tapped +
/// untapped rows instead of the whole 100-row column (pack 6.6 lesson).
///
/// DEDUP-B1: thin wrapper over the shared [AdminQuotesRow].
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
    return AdminQuotesRow(
      cells: [
        quote.reference,
        quote.fullName,
        quote.fromProduct.isEmpty ? '—' : quote.fromProduct,
        date,
      ],
      selected: selected,
      onTap: onTap,
    );
  }
}
