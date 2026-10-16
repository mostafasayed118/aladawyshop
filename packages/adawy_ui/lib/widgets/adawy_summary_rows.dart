import 'package:flutter/material.dart';

/// The summary-rows renderer (W6a): pre-computed (label, value) pairs drawn
/// as a localized label line over a body value line, 12px apart.
///
/// Extracted from the byte-identical pack `_SummaryRows` and print
/// `_PrintSummaryRows` renderers. The apps keep their row COMPUTATION
/// (option resolution, custom-size, turnaround) and hand the kit the
/// already-filtered pairs; the kit renders them verbatim. Empty [rows]
/// renders [emptyText] instead.
class AdawySummaryRows extends StatelessWidget {
  /// (label, value) pairs, pre-filtered by the caller.
  final List<(String, String)> rows;

  final String emptyText;

  const AdawySummaryRows({
    super.key,
    required this.rows,
    required this.emptyText,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    if (rows.isEmpty) {
      return Text(
        emptyText,
        style: tt.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (label, value) in rows) ...[
          Text(
            label,
            style: tt.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          Text(value, style: tt.bodyLarge),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}
