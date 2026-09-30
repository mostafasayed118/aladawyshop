import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

import '../data/pack_admin_repository.dart';

String _two(int v) => v.toString().padLeft(2, '0');

/// `yyyy-MM-dd HH:mm` (local) — one formatter for the list, the table and
/// the detail views (was duplicated as `_fmtDate`/`_fmtDateTop`).
String formatQuoteDate(int epochMs) {
  final d = DateTime.fromMillisecondsSinceEpoch(epochMs);
  return '${d.year}-${_two(d.month)}-${_two(d.day)} ${_two(d.hour)}:${_two(d.minute)}';
}

/// The quote detail rows — shared by the mobile bottom sheet and the
/// tablet/desktop side panel.
List<Widget> quoteDetailChildren(
  PackAdminQuote q,
  AppStrings str,
  TextTheme tt,
  ColorScheme scheme,
) {
  return [
    Text(
      str.packAdminDetails,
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
      str.packAdminSpecSection,
      style: tt.titleSmall?.copyWith(fontWeight: FontWeight.bold),
    ),
    const SizedBox(height: 8),
    _DetailRow(str, str.packStepLayers, q.layers.isEmpty ? null : q.layers),
    _DetailRow(str, str.packStepShape, q.shape.isEmpty ? null : q.shape),
    _DetailRow(str, str.packStepSize, q.size.isEmpty ? null : q.size),
    _DetailRow(
      str,
      str.packStepMaterial,
      q.material.isEmpty ? null : q.material,
    ),
    _DetailRow(str, str.packStepFinish, q.finish.isEmpty ? null : q.finish),
    _DetailRow(
      str,
      str.packStepExtras,
      q.extras.isEmpty ? null : q.extras.join(', '),
    ),
    _DetailRow(
      str,
      str.packStepQuantity,
      q.quantity.isEmpty ? null : q.quantity,
    ),
    _DetailRow(
      str,
      str.packBuilderFrom,
      q.product.isEmpty ? str.packAdminNoProduct : q.product,
    ),
    const SizedBox(height: 16),
    Text(
      str.packAdminContactSection,
      style: tt.titleSmall?.copyWith(fontWeight: FontWeight.bold),
    ),
    const SizedBox(height: 8),
    _DetailRow(str, str.packFieldFirstName, q.firstName),
    _DetailRow(str, str.packFieldLastName, q.lastName),
    _DetailRow(str, str.packFieldCompany, q.company.isEmpty ? null : q.company),
    _DetailRow(str, str.packFieldCountry, q.country.isEmpty ? null : q.country),
    _DetailRow(str, str.packFieldEmail, q.email),
    _DetailRow(str, str.packFieldPhone, q.phone),
    _DetailRow(str, str.packFieldNotes, q.notes.isEmpty ? null : q.notes),
  ];
}

/// Tablet/desktop details side panel — same content as the mobile sheet.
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
    final q = quote;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    if (q == null) {
      return Center(
        child: Text(
          str.packAdminEmpty,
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
              AdminQuoteCopyActions(quote: q, str: str, onCopy: onCopy),
            ],
          ),
        ),
      ),
    );
  }
}

/// Copy phone/email actions — shared by the mobile bottom sheet and the
/// side panel.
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
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => onCopy(quote.phone),
            icon: const Icon(Icons.phone_rounded, size: 18),
            label: Text(str.packAdminCopyPhone),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => onCopy(quote.email),
            icon: const Icon(Icons.alternate_email_rounded, size: 18),
            label: Text(str.packAdminCopyEmail),
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  final AppStrings str;
  final String label;
  final String? value;
  const _DetailRow(this.str, this.label, this.value);

  @override
  Widget build(BuildContext context) {
    if (value == null || value!.isEmpty) return const SizedBox.shrink();
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          Expanded(child: Text(value!, style: tt.bodyMedium)),
        ],
      ),
    );
  }
}

/// One desktop-table row. Split out (6.6) so row selection rebuilds only the
/// tapped + untapped rows instead of the whole 100-row column.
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
                  quote.product.isEmpty ? '—' : quote.product,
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
