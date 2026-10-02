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
  // Page scroll drives the laminate exploder (see _LaminateExploder).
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
                  _LaminateExploder(
                    controller: _scroll,
                    layers: laminateLayers,
                    locale: locale,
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

/// The "wow" laminate explainer: the seven layers start as a tight stack and
/// explode apart — vertical gaps open and each card fans out from center —
/// as the section rises through the viewport. Coupled to the page scroll
/// controller (position listener + own RenderBox), clamped 0..1, and sized
/// by the EXPLODED gap so no frame can overflow. Transform.translate is
/// direction-neutral (symmetric fan), so it behaves identically in AR and EN.
class _LaminateExploder extends StatefulWidget {
  final ScrollController controller;
  final List<LaminateLayer> layers;
  final String locale;
  const _LaminateExploder({
    required this.controller,
    required this.layers,
    required this.locale,
  });

  @override
  State<_LaminateExploder> createState() => _LaminateExploderState();
}

class _LaminateExploderState extends State<_LaminateExploder> {
  double _explode = 0; // 0 = collapsed, 1 = fully exploded

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
    widget.controller.addListener(_update);
  }

  @override
  void didUpdateWidget(covariant _LaminateExploder old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_update);
      widget.controller.addListener(_update);
    }
  }

  void _update() {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    if (!widget.controller.hasClients) return;
    final viewport = widget.controller.position.viewportDimension;
    final top = box.localToGlobal(Offset.zero).dy;
    // Collapsed while the section top is still below the fold, fully
    // exploded once it rises to 45% of the viewport height.
    final t = ((top - viewport * 0.45) / (viewport * 0.55)).clamp(0.0, 1.0);
    final e = Curves.easeOutCubic.transform(1 - t);
    if ((e - _explode).abs() > 0.002) setState(() => _explode = e);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_update);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final gap = 4.0 + 14.0 * _explode;
    final n = widget.layers.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, layer) in widget.layers.indexed) ...[
          if (i > 0) SizedBox(height: gap),
          Transform.translate(
            offset: Offset((i - (n - 1) / 2) * 10 * (1 - _explode), 0),
            child: GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.secondary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      layer.code,
                      style: tt.labelMedium?.copyWith(color: scheme.secondary),
                      textDirection: TextDirection.ltr,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      layer.role(widget.locale),
                      style: tt.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '#${i + 1}',
                    style: tt.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    textDirection: TextDirection.ltr,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
