import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/data/mock_data.dart';
import '../../../../shared/domain/pack_models.dart';

/// Pushed detail screen for one catalogue format — hero image, spec rows,
/// the laminate explainer and a "get a quote" CTA into the builder tab.
class ProductDetailPage extends StatelessWidget {
  final String slug;
  const ProductDetailPage({super.key, required this.slug});

  @override
  Widget build(BuildContext context) {
    final product = products.where((p) => p.slug == slug).firstOrNull;
    if (product == null) {
      return Scaffold(
        appBar: AdawyAppBar(title: context.str.packNavCatalog),
        body: const Center(child: Text('404')),
      );
    }
    return _DetailBody(product: product);
  }
}

class _DetailBody extends StatelessWidget {
  final PackProduct product;
  const _DetailBody({required this.product});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final locale = Localizations.localeOf(context).languageCode;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final specs = <String, String>{
      if (product.layers != null) str.packSpecLayers: product.layers!,
      if (product.materials != null) str.packSpecMaterials: product.materials!,
      if (product.colors != null) str.packSpecColors: product.colors!,
      if (product.finish != null) str.packSpecFinish: product.finish!,
      if (product.closure != null) str.packSpecClosure: product.closure!,
    };
    final catLabel = switch (product.category) {
      ProductCategory.rolls => str.packCatRolls,
      ProductCategory.bags => str.packCatBags,
      ProductCategory.specialty => str.packCatSpecialty,
    };
    return Scaffold(
      appBar: AdawyAppBar(title: product.name(locale)),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: () => context.go('/builder?from=${product.slug}'),
            icon: const Icon(Icons.tune_rounded),
            label: Text(str.packCtaQuote),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: AspectRatio(
                aspectRatio: 1.6,
                child: CachedNetworkImage(
                  imageUrl: product.imageUrl,
                  fit: BoxFit.cover,
                  errorWidget: (_, _, _) => Container(
                    color: scheme.surfaceContainerHighest,
                    child: Icon(Icons.inventory_2_outlined,
                        size: 56, color: scheme.onSurfaceVariant),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: scheme.secondary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(catLabel,
                      style: tt.labelMedium?.copyWith(color: scheme.secondary)),
                ),
                if (product.colors != null)
                  Text('${str.packSpecColors}: ${product.colors}',
                      style: tt.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
              ],
            ),
            const SizedBox(height: 12),
            Text(product.desc(locale), style: tt.bodyLarge),
            const SizedBox(height: 20),
            SectionHeader(title: str.packDetailSpecs),
            const SizedBox(height: 8),
            GlassCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final entry in specs.entries)
                    Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(entry.key,
                                    style: tt.bodyMedium
                                        ?.copyWith(color: scheme.onSurfaceVariant)),
                              ),
                              Text(entry.value,
                                  style: tt.titleSmall,
                                  textDirection: TextDirection.ltr),
                            ],
                          ),
                        ),
                        if (entry.key != specs.keys.last)
                          Divider(height: 1, indent: 16, color: scheme.outlineVariant),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SectionHeader(title: str.packLaminateTitle),
            const SizedBox(height: 4),
            Text(str.packLaminateSub, style: tt.bodySmall),
            const SizedBox(height: 10),
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: laminateLayers.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final layer = laminateLayers[i];
                  return SizedBox(
                    width: 108,
                    child: GlassCard(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(layer.code,
                              style: tt.titleSmall?.copyWith(color: scheme.secondary),
                              textDirection: TextDirection.ltr),
                          const SizedBox(height: 4),
                          Text(layer.role(locale),
                              style: tt.labelSmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
