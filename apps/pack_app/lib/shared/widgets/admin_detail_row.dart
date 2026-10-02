import 'package:flutter/material.dart';

/// One admin-console detail row (W4 S-4): fixed-width muted label beside an
/// expanded value; renders nothing when [value] is null or empty. Shared by
/// the quote-details and contact-message-details consoles.
class AdminDetailRow extends StatelessWidget {
  final String label;
  final String? value;

  const AdminDetailRow({super.key, required this.label, this.value});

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
