import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:pack_app/shared/data/pack_asset_prefixes.dart';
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
      // TASK 34-S16 shape (shop): unknown slug was a bare '404' — localized
      // guidance now; the CTA pops when pushed, go('/home') covers the
      // deep-link case where the stack is empty.
      final str = context.str;
      return Scaffold(
        appBar: AdawyAppBar(title: str.packNavCatalog),
        body: AdawyNotFoundView(
          message: str.packNoResults,
          code: '#$slug',
          actionLabel: str.back,
          onAction: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
      );
    }
    return _DetailBody(product: product);
  }
}

class _DetailBody extends StatefulWidget {
  final PackProduct product;
  const _DetailBody({required this.product});

  @override
  State<_DetailBody> createState() => _DetailBodyState();
}

class _DetailBodyState extends State<_DetailBody> {
  // Page scroll drives the laminate exploder (AdawyLaminateExploder).
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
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
      // Sticky CTA on every window class (approved spec: desktop calls it
      // out explicitly) — AdawyContentWidth caps it on ultra-wide so the
      // button never stretches across the screen.
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: AdawyContentWidth(
            child: FilledButton.icon(
              onPressed: () => context.go('/builder?from=${product.slug}'),
              icon: const Icon(Icons.tune_rounded),
              label: Text(str.packCtaQuote),
            ),
          ),
        ),
      ),
      // Mobile: image stacked above the spec column. Tablet/desktop: image
      // left, specs right (ResponsiveTwoPane). Content capped at the wide
      // breakpoint; the SAME scroll controller drives the laminate exploder
      // in both shapes.
      body: AdawyContentWidth(
        child: SingleChildScrollView(
          controller: _scroll,
          padding: const EdgeInsets.all(16),
          child: ResponsiveTwoPane(
            firstFlex: 5,
            secondFlex: 7,
            gap: 24,
            first: SizedBox(
              width: double.infinity,
              child: _buildImage(product, scheme),
            ),
            second: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildBadges(product, str, tt, scheme, catLabel),
                  const SizedBox(height: 12),
                  Text(product.desc(locale), style: tt.bodyLarge),
                  const SizedBox(height: 20),
                  SectionHeader(title: str.packDetailSpecs),
                  const SizedBox(height: 8),
                  _buildSpecsCard(specs, tt, scheme),
                  const SizedBox(height: 20),
                  SectionHeader(title: str.packLaminateTitle),
                  const SizedBox(height: 4),
                  Text(str.packLaminateSub, style: tt.bodySmall),
                  const SizedBox(height: 10),
                  AdawyLaminateExploder(
                    controller: _scroll,
                    layers: [
                      for (final l in laminateLayers)
                        AdawyLaminateLayer(code: l.code, label: l.role(locale)),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImage(PackProduct product, ColorScheme scheme) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: 1.6,
        child: AdawyProductImage(
          imageUrl: product.imageUrl,
          assetPrefixes: PackAssetPrefixes.table,
          fit: BoxFit.cover,
          errorWidget: (_, _, _) => Container(
            color: scheme.surfaceContainerHighest,
            child: Icon(
              Icons.inventory_2_outlined,
              size: 56,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBadges(
    PackProduct product,
    AppStrings str,
    TextTheme tt,
    ColorScheme scheme,
    String catLabel,
  ) {
    return Wrap(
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
          child: Text(
            catLabel,
            style: tt.labelMedium?.copyWith(color: scheme.secondary),
          ),
        ),
        if (product.colors != null)
          Text(
            '${str.packSpecColors}: ${product.colors}',
            style: tt.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
      ],
    );
  }

  Widget _buildSpecsCard(
    Map<String, String> specs,
    TextTheme tt,
    ColorScheme scheme,
  ) {
    return GlassCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final entry in specs.entries)
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          entry.key,
                          style: tt.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Text(
                        entry.value,
                        style: tt.titleSmall,
                        textDirection: TextDirection.ltr,
                      ),
                    ],
                  ),
                ),
                if (entry.key != specs.keys.last)
                  Divider(height: 1, indent: 16, color: scheme.outlineVariant),
              ],
            ),
        ],
      ),
    );
  }
}
