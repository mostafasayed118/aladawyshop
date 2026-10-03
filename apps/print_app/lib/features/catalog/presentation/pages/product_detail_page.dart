import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/data/mock_data.dart';
import '../../../../shared/domain/print_models.dart';

/// Pushed detail screen for one catalogue product — category pill, spec
/// rows and a "get a quote" CTA into the builder tab. Unknown slug renders
/// the localized not-found view (shop TASK 34-S16 shape).
class ProductDetailPage extends StatelessWidget {
  final String slug;
  const ProductDetailPage({super.key, required this.slug});

  @override
  Widget build(BuildContext context) {
    final product = printProducts
        .where((p) => p.slug == slug)
        .firstOrNull;
    if (product == null) {
      final str = context.str;
      return Scaffold(
        appBar: AdawyAppBar(title: str.printNavCatalog),
        body: AdawyNotFoundView(
          message: str.printNoResults,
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

class _DetailBody extends StatelessWidget {
  final PrintProduct product;
  const _DetailBody({required this.product});

  @override
  Widget build(BuildContext context) {
    final product = this.product;
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final specs = <String, String>{
      if (product.paper != null) str.printSpecPaper: product.paper!,
      if (product.sizes != null) str.printSpecSizes: product.sizes!,
      if (product.colors != null) str.printSpecColors: product.colors!,
      if (product.finish != null) str.printSpecFinish: product.finish!,
      if (product.turnaround != null) str.printSpecTurnaround: product.turnaround!,
    };
    final catLabel = switch (product.category) {
      PrintCategory.offset => str.printCatOffset,
      PrintCategory.digital => str.printCatDigital,
      PrintCategory.signage => str.printCatSignage,
    };
    return Scaffold(
      appBar: AdawyAppBar(title: product.name(
        Localizations.localeOf(context).languageCode,
      )),
      // Sticky CTA on every window class — AdawyContentWidth caps it on
      // ultra-wide so the button never stretches across the screen.
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: AdawyContentWidth(
            child: FilledButton.icon(
              onPressed: () => context.go('/builder?from=${product.slug}'),
              icon: const Icon(Icons.tune_rounded),
              label: Text(str.printCtaQuote),
            ),
          ),
        ),
      ),
      body: AdawyContentWidth(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ResponsiveTwoPane(
            firstFlex: 5,
            secondFlex: 7,
            gap: 24,
            first: Column(
              children: [
                // Mock phase: no imagery yet (bundled assets are a future
                // task) — a theme-owned icon panel stands in.
                AspectRatio(
                  aspectRatio: 1.6,
                  child: Container(
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.print_rounded,
                      size: 56,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            second: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    AdawyPill(label: catLabel, color: scheme.secondary),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  product.desc(
                    Localizations.localeOf(context).languageCode,
                  ),
                  style: tt.bodyLarge,
                ),
                const SizedBox(height: 20),
                SectionHeader(title: str.printDetailSpecs),
                const SizedBox(height: 8),
                AdawySpecCard(specs: specs),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
