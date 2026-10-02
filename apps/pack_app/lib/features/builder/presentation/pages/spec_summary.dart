import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../../../../shared/data/mock_data.dart';
import '../../../../shared/data/pack_asset_prefixes.dart';
import '../../../../shared/domain/pack_models.dart';
import '../cubit/bag_builder_cubit.dart';

/// Tablet/desktop side panel — product preview (when the wizard was entered
/// "from" a catalog product) above the LIVE spec summary. Rebuilds from the
/// same BagBuilderState the wizard consumes, so it tracks every pick.
class BuilderSpecPanel extends StatelessWidget {
  final BagBuilderState state;

  const BuilderSpecPanel({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context).languageCode;
    PackProduct? product;
    for (final p in products) {
      if (p.slug == state.spec.product) {
        product = p;
        break;
      }
    }
    return Container(
      color: scheme.surfaceContainerLowest,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (product != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: AspectRatio(
                    aspectRatio: 2.4,
                    child: AdawyProductImage(
                      imageUrl: product.imageUrl,
                      assetPrefixes: PackAssetPrefixes.table,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => Container(
                        color: scheme.surfaceContainerHighest,
                        child: Icon(
                          Icons.inventory_2_outlined,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(product.name(locale), style: tt.titleMedium),
                const SizedBox(height: 16),
              ],
              Text(str.packSummaryTitle, style: tt.titleMedium),
              const SizedBox(height: 12),
              _SummaryRows(state: state),
            ],
          ),
        ),
      ),
    );
  }
}

/// The spec rows — shared by the mobile bottom sheet and the side panel.
class _SummaryRows extends StatelessWidget {
  final BagBuilderState state;

  const _SummaryRows({required this.state});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context).languageCode;
    final spec = state.spec;

    String? labelOf(String? id, List<BuildOption> options) {
      if (id == null) return null;
      for (final o in options) {
        if (o.id == id) return o.label(locale);
      }
      return null;
    }

    final separator = locale.startsWith('ar') ? '، ' : ', ';
    final rows = <(String, String)>[
      (str.packStepLayers, labelOf(spec.layers, buildOptions.layers) ?? ''),
      (str.packStepShape, labelOf(spec.shape, buildOptions.shapes) ?? ''),
      (str.packStepSize, labelOf(spec.size, buildOptions.sizes) ?? ''),
      (
        str.packStepMaterial,
        labelOf(spec.materialFamily, buildOptions.materialFamilies) ?? '',
      ),
      (str.packStepFinish, labelOf(spec.finish, buildOptions.finishes) ?? ''),
      (
        str.packStepExtras,
        spec.extras
            .map((id) => labelOf(id, buildOptions.extras))
            .whereType<String>()
            .join(separator),
      ),
      (
        str.packStepQuantity,
        labelOf(spec.quantity, buildOptions.quantities) ?? '',
      ),
      (str.packStepAbout, '${spec.firstName} ${spec.lastName}'.trim()),
      (
        str.packStepContact,
        [spec.email, spec.phone].where((s) => s.isNotEmpty).join(' · '),
      ),
      (str.packBuilderFrom, spec.product),
    ].where((r) => r.$2.isNotEmpty).toList();

    if (rows.isEmpty) {
      return Text(
        str.packSummaryEmpty,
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
class BuilderSummarySheet extends StatelessWidget {
  final BagBuilderState state;

  const BuilderSummarySheet({super.key, required this.state});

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
              Text(str.packSummaryTitle, style: tt.titleLarge),
              const SizedBox(height: 16),
              _SummaryRows(state: state),
            ],
          ),
        ),
      ),
    );
  }
}
