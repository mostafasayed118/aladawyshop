import 'package:flutter/material.dart';

/// One admin-console detail row: fixed-width muted label beside an expanded
/// value; renders nothing when [value] is null or empty. Shared by the
/// quote-details and contact-message-details consoles.
///
/// Provenance (KIT-PROMOTE 2026-10-04): promoted from the byte-identical
/// pack/print admin clones (`pack_app`/`print_app`
/// `shared/widgets/admin_detail_row.dart`, originally W4 S-4). Satisfies
/// governance §4.1 — a package in `packages/` must serve >= 2 apps.
class AdawyAdminDetailRow extends StatelessWidget {
  final String label;
  final String? value;

  const AdawyAdminDetailRow({super.key, required this.label, this.value});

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
