import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../../../../shared/data/mock_data.dart';
import '../../../../shared/data/pack_asset_prefixes.dart';
import '../../../../shared/domain/pack_models.dart';
import '../cubit/bag_builder_cubit.dart';

/// Tablet/desktop side panel  product preview (when the wizard was entered
/// "from" a catalog product) above the LIVE spec summary. Rebuilds from the
/// same BagBuilderState the wizard consumes, so it tracks every pick.
/// W6a: the scaffold rides the kit [AdawySpecPanel]; this class stays as the
/// app-side delegate (preview + row computation stay here).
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
    return AdawySpecPanel(
      title: str.packSummaryTitle,
      leading: product == null
          ? const []
          : [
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
            ],
      child: _SummaryRows(state: state),
    );
  }
}

/// The spec rows  shared by the mobile bottom sheet and the side panel.
/// W6a: the renderer rides the kit [AdawySummaryRows]; this class keeps the
/// app-specific row computation over [buildOptions].
class _SummaryRows extends StatelessWidget {
  final BagBuilderState state;

  const _SummaryRows({required this.state});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final locale = Localizations.localeOf(context).languageCode;
    final spec = state.spec;

    String? labelOf(String? id, List<BuildOption> options) {
      if (id == null) return null;
      for (final o in options) {
        if (o.id == id) return o.label(locale);
      }
      return null;
    }

    final separator = str.packSpecSeparator;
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

    return AdawySummaryRows(rows: rows, emptyText: str.packSummaryEmpty);
  }
}

/// Mobile spec summary  the app-bar button opens this as a bottom sheet.
/// W6a: the scaffold rides the kit [AdawySummarySheet].
class BuilderSummarySheet extends StatelessWidget {
  final BagBuilderState state;

  const BuilderSummarySheet({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return AdawySummarySheet(
      title: str.packSummaryTitle,
      child: _SummaryRows(state: state),
    );
  }
}
