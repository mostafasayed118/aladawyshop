import 'package:flutter/material.dart';

import 'adawy_admin_detail_row.dart';

/// One injected detail row: a muted label beside an optional value.
/// null/empty values render nothing ([AdawyAdminDetailRow] contract).
typedef AdminDetailEntry = ({String label, String? value});

/// A titled group of [AdminDetailEntry]s — the Spec / Contact sections of
/// the extracted pack/print details consoles.
class AdminDetailSection {
  final String title;
  final List<AdminDetailEntry> rows;

  const AdminDetailSection({required this.title, required this.rows});
}

/// Shared renderer for the detail-children column (header + titled
/// sections + rows, reusing [AdawyAdminDetailRow]). Used by
/// [AdminQuoteDetailsView]'s scaffold AND by the mobile bottom sheets,
/// which build the same children inside their own scrollable — the apps'
/// `quoteDetailChildren` delegates here so both paths render identically.
List<Widget> adminQuoteDetailChildren({
  required TextTheme tt,
  required ColorScheme scheme,
  required String title,
  required String reference,
  required String dateText,
  required List<AdminDetailSection> sections,
}) {
  return [
    Text(title, style: tt.titleSmall?.copyWith(color: scheme.onSurfaceVariant)),
    const SizedBox(height: 4),
    Text(
      reference,
      style: tt.titleLarge?.copyWith(fontWeight: FontWeight.bold),
    ),
    const SizedBox(height: 4),
    Text(dateText, style: tt.bodySmall),
    for (final section in sections) ...[
      const SizedBox(height: 16),
      Text(
        section.title,
        style: tt.titleSmall?.copyWith(fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      for (final row in section.rows)
        AdawyAdminDetailRow(label: row.label, value: row.value),
    ],
  ];
}

/// Tablet/desktop admin details side panel — same content as the mobile
/// sheet.
///
/// Provenance (DEDUP-B1 2026-10-10): extracted from the byte-identical
/// pack/print admin clones (`AdminQuoteDetailsPanel`/
/// `PrintAdminQuoteDetailsPanel`). The app-specific rows (pack's bag spec
/// vs print's paper spec) stay in the apps: the caller injects the
/// (label, value) detail rows via [sectionsOf], rendered here with the
/// shared [AdawyAdminDetailRow]; [actionsOf] carries the copy actions.
class AdminQuoteDetailsView<T> extends StatelessWidget {
  final T? quote;
  final String emptyText;

  /// "Details" heading above the reference.
  final String title;
  final String Function(T) referenceOf;
  final String Function(T) dateTextOf;
  final List<AdminDetailSection> Function(T) sectionsOf;

  /// Footer actions (copy phone/email) — null = none.
  final Widget? Function(T)? actionsOf;

  const AdminQuoteDetailsView({
    super.key,
    required this.quote,
    required this.emptyText,
    required this.title,
    required this.referenceOf,
    required this.dateTextOf,
    required this.sectionsOf,
    this.actionsOf,
  });

  @override
  Widget build(BuildContext context) {
    final q = quote;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    if (q == null) {
      return Center(
        child: Text(
          emptyText,
          style: tt.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
      );
    }
    final actions = actionsOf?.call(q);
    return Container(
      color: scheme.surfaceContainerLowest,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...adminQuoteDetailChildren(
                tt: tt,
                scheme: scheme,
                title: title,
                reference: referenceOf(q),
                dateText: dateTextOf(q),
                sections: sectionsOf(q),
              ),
              if (actions != null) ...[const SizedBox(height: 16), actions],
            ],
          ),
        ),
      ),
    );
  }
}

/// Copy phone/email actions — shared by the mobile bottom sheet and the
/// side panel.
///
/// Provenance (DEDUP-B1 2026-10-10): extracted from the byte-identical
/// pack/print clones (`AdminQuoteCopyActions`/
/// `PrintAdminQuoteCopyActions`); labels + values injected (HARD RULE 1).
class AdminCopyActions extends StatelessWidget {
  final String phoneValue;
  final String emailValue;
  final String phoneLabel;
  final String emailLabel;
  final ValueChanged<String> onCopy;

  const AdminCopyActions({
    super.key,
    required this.phoneValue,
    required this.emailValue,
    required this.phoneLabel,
    required this.emailLabel,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => onCopy(phoneValue),
            icon: const Icon(Icons.phone_rounded, size: 18),
            label: Text(phoneLabel),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => onCopy(emailValue),
            icon: const Icon(Icons.alternate_email_rounded, size: 18),
            label: Text(emailLabel),
          ),
        ),
      ],
    );
  }
}
