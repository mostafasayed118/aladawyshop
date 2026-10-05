import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/data/mock_data.dart';
import '../../../../shared/domain/print_models.dart';

/// Home tab — the press landing: hero, a most-requested catalogue preview
/// and the closing tagline (pack_app home shape, print-scoped content).
class PrintHomePage extends StatelessWidget {
  const PrintHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final locale = Localizations.localeOf(context).languageCode;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AdawyAppBar(title: str.printAppName),
      body: AdawyContentWidth(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Hero — theme-owned surfaces only (HARD RULE 2).
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      str.printHomeHeroTitle,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      str.printHomeHeroSub,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => context.go('/catalog'),
                      icon: const Icon(Icons.print_rounded),
                      label: Text(str.printViewCatalog),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SectionHeader(
                  title: str.printProductsSection,
                  count: printProducts.length,
                ),
              ),
              // 180: the icon + 2-line teaser must survive test-font metrics
              // (AHEM renders every glyph fontSize-wide/tall — lesson record).
              // R3 a11y: the strip is fixed-height, so its text scale clamps
              // at 1.4 — large-type users still get partial scaling without
              // the card column overflowing.
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.4,
                child: SizedBox(
                  height: 180,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    scrollDirection: Axis.horizontal,
                    itemCount: printProducts.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, i) => _PreviewCard(
                      product: printProducts[i],
                      locale: locale,
                      onTap: () => context.go('/catalog'),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  str.printFooterTagline,
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One catalogue teaser card in the home preview strip.
class _PreviewCard extends StatelessWidget {
  final PrintProduct product;
  final String locale;
  final VoidCallback onTap;
  const _PreviewCard({
    required this.product,
    required this.locale,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return GlassCard(
      onTap: onTap,
      child: SizedBox(
        width: 220,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.print_outlined, color: scheme.secondary),
            const SizedBox(height: 8),
            Text(
              product.name(locale),
              style: tt.titleSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              product.desc(locale),
              style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
