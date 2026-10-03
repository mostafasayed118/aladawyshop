import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

import '../../../../shared/data/mock_data.dart';
import '../../../../shared/domain/print_models.dart';
import '../cubit/print_quote_cubit.dart';

/// Tablet/desktop side panel — the LIVE spec summary beside the wizard.
/// Rebuilds from the same PrintQuoteState the wizard consumes, so it tracks
/// every pick. (Mobile uses the app-bar bottom sheet below.)
class PrintBuilderSpecPanel extends StatelessWidget {
  final PrintQuoteState state;

  const PrintBuilderSpecPanel({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.surfaceContainerLowest,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(str.printSummaryTitle, style: tt.titleMedium),
              const SizedBox(height: 12),
              _PrintSummaryRows(state: state),
            ],
          ),
        ),
      ),
    );
  }
}

/// The spec rows — shared by the mobile bottom sheet and the side panel.
/// Option ids resolve to localized labels through [printOptionGroups].
class _PrintSummaryRows extends StatelessWidget {
  final PrintQuoteState state;

  const _PrintSummaryRows({required this.state});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context).languageCode;
    final spec = state.spec;

    String? labelOf(String? id, List<PrintOption> options) {
      if (id == null) return null;
      for (final o in options) {
        if (o.id == id) return o.label(locale);
      }
      return null;
    }

    final paper = printOptionGroups[0];
    final size = printOptionGroups[1];
    final finish = printOptionGroups[2];
    final quantity = printOptionGroups[3];
    final sizeValue = labelOf(spec.size, size.options);
    // Turnaround is READ-ONLY product data — shown only when the wizard
    // was entered from a catalog product (`?from=<slug>`); it is never a
    // wizard pick.
    PrintProduct? fromProduct;
    for (final p in printProducts) {
      if (p.slug == spec.fromProduct) {
        fromProduct = p;
        break;
      }
    }
    final rows = <(String, String)>[
      (str.printStepPaper, labelOf(spec.paper, paper.options) ?? ''),
      // Custom size shows the free-text follow-up instead of the raw id.
      (
        str.printStepSize,
        spec.size == 'custom'
            ? (spec.customSizeText ?? str.printCustomSizeLabel)
            : (sizeValue ?? ''),
      ),
      (str.printStepFinish, labelOf(spec.finish, finish.options) ?? ''),
      (
        str.printStepQuantity,
        labelOf(spec.quantity, quantity.options) ?? '',
      ),
      (
        str.printStepContact,
        [
          '${spec.firstName} ${spec.lastName}'.trim(),
          spec.email,
          spec.phone,
          spec.company ?? '',
        ].where((s) => s.isNotEmpty).join(' · '),
      ),
      (str.printBuilderFrom, spec.fromProduct),
      if (fromProduct?.turnaround != null)
        (str.printSpecTurnaround, fromProduct!.turnaround!),
    ].where((r) => r.$2.isNotEmpty).toList();

    if (rows.isEmpty) {
      return Text(
        str.printSummaryEmpty,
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

/// Mobile spec summary — the app-bar button opens this as a bottom sheet.
class PrintBuilderSummarySheet extends StatelessWidget {
  final PrintQuoteState state;

  const PrintBuilderSummarySheet({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.75,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(str.printSummaryTitle, style: tt.titleLarge),
              const SizedBox(height: 16),
              _PrintSummaryRows(state: state),
            ],
          ),
        ),
      ),
    );
  }
}
