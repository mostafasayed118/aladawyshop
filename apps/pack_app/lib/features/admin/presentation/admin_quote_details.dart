import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../data/pack_admin_repository.dart';

/// `yyyy-MM-dd HH:mm` (local) — one formatter for the list, the table and
/// the detail views (was duplicated as `_fmtDate`/`_fmtDateTop`).
/// DEDUP-B1: the implementation is the shared [formatAdminTimestamp]; this
/// public name stays for the local importers (contact_admin_section).
String formatQuoteDate(int epochMs) => formatAdminTimestamp(epochMs);

/// The quote detail rows — shared by the mobile bottom sheet and the
/// tablet/desktop side panel.
///
/// DEDUP-B1: the column scaffolding (header/reference/date + titled
/// sections) is the shared [adminQuoteDetailChildren]; only the PACK spec
/// rows (layers/shape/material/extras/...) and labels remain here.
List<Widget> quoteDetailChildren(
  PackAdminQuote q,
  AppStrings str,
  TextTheme tt,
  ColorScheme scheme,
) {
  return adminQuoteDetailChildren(
    tt: tt,
    scheme: scheme,
    title: str.packAdminDetails,
    reference: q.reference,
    dateText: formatQuoteDate(q.createdAt),
    sections: _quoteDetailSections(q, str),
  );
}

List<AdminDetailSection> _quoteDetailSections(
  PackAdminQuote q,
  AppStrings str,
) => [
  AdminDetailSection(
    title: str.packAdminSpecSection,
    rows: [
      (label: str.packStepLayers, value: q.layers.isEmpty ? null : q.layers),
      (label: str.packStepShape, value: q.shape.isEmpty ? null : q.shape),
      (label: str.packStepSize, value: q.size.isEmpty ? null : q.size),
      (
        label: str.packStepMaterial,
        value: q.material.isEmpty ? null : q.material,
      ),
      (label: str.packStepFinish, value: q.finish.isEmpty ? null : q.finish),
      (
        label: str.packStepExtras,
        value: q.extras.isEmpty ? null : q.extras.join(', '),
      ),
      (
        label: str.packStepQuantity,
        value: q.quantity.isEmpty ? null : q.quantity,
      ),
      (
        label: str.packBuilderFrom,
        value: q.product.isEmpty ? str.packAdminNoProduct : q.product,
      ),
    ],
  ),
  AdminDetailSection(
    title: str.packAdminContactSection,
    rows: [
      (label: str.packFieldFirstName, value: q.firstName),
      (label: str.packFieldLastName, value: q.lastName),
      (
        label: str.packFieldCompany,
        value: q.company.isEmpty ? null : q.company,
      ),
      (
        label: str.packFieldCountry,
        value: q.country.isEmpty ? null : q.country,
      ),
      (label: str.packFieldEmail, value: q.email),
      (label: str.packFieldPhone, value: q.phone),
      (label: str.packFieldNotes, value: q.notes.isEmpty ? null : q.notes),
    ],
  ),
];

/// Tablet/desktop details side panel — same content as the mobile sheet.
///
/// DEDUP-B1: thin wrapper over the shared [AdminQuoteDetailsView] — the
/// scaffold, empty state and footer actions moved to the kit; the pack
/// spec rows stay in [_quoteDetailSections].
class AdminQuoteDetailsPanel extends StatelessWidget {
  final PackAdminQuote? quote;
  final AppStrings str;
  final ValueChanged<String> onCopy;

  const AdminQuoteDetailsPanel({
    super.key,
    required this.quote,
    required this.str,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return AdminQuoteDetailsView<PackAdminQuote>(
      quote: quote,
      emptyText: str.packAdminEmpty,
      title: str.packAdminDetails,
      referenceOf: (q) => q.reference,
      dateTextOf: (q) => formatQuoteDate(q.createdAt),
      sectionsOf: (q) => _quoteDetailSections(q, str),
      actionsOf: (q) =>
          AdminQuoteCopyActions(quote: q, str: str, onCopy: onCopy),
    );
  }
}

/// Copy phone/email actions — shared by the mobile bottom sheet and the
/// side panel.
///
/// DEDUP-B1: thin wrapper over the shared [AdminCopyActions] (labels +
/// values injected).
class AdminQuoteCopyActions extends StatelessWidget {
  final PackAdminQuote quote;
  final AppStrings str;
  final ValueChanged<String> onCopy;

  const AdminQuoteCopyActions({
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
      phoneLabel: str.packAdminCopyPhone,
      emailLabel: str.packAdminCopyEmail,
      onCopy: onCopy,
    );
  }
}

/// One desktop-table row. Split out (6.6) so row selection rebuilds only
/// the tapped + untapped rows instead of the whole 100-row column.
///
/// DEDUP-B1: thin wrapper over the shared [AdminQuotesRow].
class AdminQuoteRow extends StatelessWidget {
  final PackAdminQuote quote;
  final bool selected;
  final String date;
  final VoidCallback onTap;
  const AdminQuoteRow({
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
        quote.product.isEmpty ? '—' : quote.product,
        date,
      ],
      selected: selected,
      onTap: onTap,
    );
  }
}
