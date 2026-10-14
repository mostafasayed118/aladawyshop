import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/data/mock_data.dart';
import 'hero_section.dart';
import 'home_sections.dart';

/// Home tab  mirrors aladawypack.com/: hero, by-the-numbers, the four-step
/// line, the partner marquee, a catalogue preview and the closing CTA.
class PackHomePage extends StatefulWidget {
  const PackHomePage({super.key});

  @override
  State<PackHomePage> createState() => _PackHomePageState();
}

class _PackHomePageState extends State<PackHomePage> {
  // Owned here so PartnersMarquee can pause its driver when scrolled
  // fully offscreen (see PartnersMarquee.pageScroll).
  final ScrollController _pageScroll = ScrollController();

  @override
  void dispose() {
    _pageScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final locale = Localizations.localeOf(context).languageCode;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AdawyAppBar(title: str.packAppName),
      body: SingleChildScrollView(
        controller: _pageScroll,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const HeroSection(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SectionHeader(
                title: str.packProcessSection,
                count: processSteps.length,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                str.packProcessSub,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            ProcessGrid(steps: processSteps, locale: locale),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SectionHeader(title: str.packPartnersSection),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: PartnersMarquee(
                partners: partners,
                pageScroll: _pageScroll,
                // IMP-5a: this page IS shell branch 0 (router.dart) —
                // the driver idles while another tab shows.
                branchIndex: 0,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                str.packPartnersSub,
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SectionHeader(
                title: str.packProductsSection,
                count: products.length,
                action: str.packViewCatalog,
                onAction: () => context.go('/catalog'),
              ),
            ),
            SizedBox(
              height: 260,
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                scrollDirection: Axis.horizontal,
                itemCount: 7,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) => ProductPreviewCard(
                  product: products[i],
                  locale: locale,
                  onTap: () => context.go('/catalog'),
                ),
              ),
            ),
            ClosingCta(background: scheme.primary, onPrimary: scheme.onPrimary),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                str.packFooterTagline,
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
