import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/content/catalog_models.dart';
import '../../../../shared/content/group_content_models.dart';
import '../../../../shared/utils/launch_external.dart';
import '../../../../shared/widgets/async_status_view.dart';
import '../../../catalog/presentation/cubit/catalog_cubit.dart';
import '../../../catalog/presentation/widgets/product_card.dart';
import '../../../home/presentation/widgets/contact_footer.dart';
import '../../../home/presentation/widgets/factories_strip.dart';
import '../cubit/companies_cubit.dart';

/// Pushed company-detail route (/company/:id): hero band, story,
/// offerings, the company's product strip (pack/supplies only), the
/// company's own locations, the shared contact band, share. Resolves its
/// [CompanyInfo] from CompaniesCubit; an unknown id renders a 404 view
/// (content is async, so the router itself can't 404 here).
class CompanyDetailPage extends StatelessWidget {
  final String companyId;

  const CompanyDetailPage({super.key, required this.companyId});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<CompaniesCubit>(
          create: (_) => GetIt.instance<CompaniesCubit>()..load(),
        ),
        BlocProvider<CatalogCubit>(
          create: (_) => GetIt.instance<CatalogCubit>()..load(),
        ),
      ],
      child: _CompanyDetailView(companyId: companyId),
    );
  }
}

class _CompanyDetailView extends StatelessWidget {
  final String companyId;

  const _CompanyDetailView({required this.companyId});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(title: str.groupNavCompanies),
      body: BlocBuilder<CompaniesCubit, CompaniesState>(
        builder: (context, state) {
          final match = state.status == CompaniesStatus.ready
              ? state.content!.companies
                    .where((c) => c.id == companyId)
                    .firstOrNull
              : null;
          return AsyncStatusView(
            loading: state.status == CompaniesStatus.loading
                ? const Center(child: CircularProgressIndicator())
                : null,
            failureText: str.groupLoadError,
            ready: state.status == CompaniesStatus.ready
                ? match == null
                      ? Center(child: Text(str.groupDetailNotFound))
                      : BlocBuilder<CatalogCubit, CatalogState>(
                          builder: (context, catalog) {
                            final content = state.content!;
                            final names = catalog.status == CatalogStatus.ready
                                ? {
                                    for (final c in content.companies)
                                      c.id: c.name,
                                  }
                                : const <String, BiText>{};
                            final products =
                                catalog.status == CatalogStatus.ready
                                ? [
                                    for (final p
                                        in catalog.content!.packProducts.where(
                                          (p) => p.companyId == companyId,
                                        ))
                                      p.hit,
                                    for (final s
                                        in catalog.content!.shopItems.where(
                                          (s) => s.companyId == companyId,
                                        ))
                                      s.hit,
                                  ]
                                : const <CatalogHit>[];
                            return _DetailBody(
                              company: match,
                              contact: content.contact,
                              locations: content.locations
                                  .where((l) => l.companyId == companyId)
                                  .toList(),
                              products: products,
                              companyNames: names,
                            );
                          },
                        )
                : null,
          );
        },
      ),
    );
  }
}

/// The company's product strip — pack formats or shop shelf items, capped
/// at 8 with a "browse all" button into the global search screen.
class _CompanyProductsSection extends StatelessWidget {
  final List<CatalogHit> products;
  final Map<String, BiText> companyNames;

  const _CompanyProductsSection({
    required this.products,
    required this.companyNames,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final locale = Localizations.localeOf(context).languageCode;
    final shown = products.take(8).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SectionHeader(
            title: str.groupProductsSection,
            count: products.length,
          ),
        ),
        SizedBox(
          height: 240,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: shown.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) => ProductCard(
              product: shown[i],
              companyLabel:
                  companyNames[shown[i].companyId]?.byLocale(locale) ?? '',
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: OutlinedButton.icon(
            onPressed: () => context.push('/search'),
            icon: const Icon(Icons.search_rounded),
            label: Text(str.groupSearchAll),
          ),
        ),
      ],
    );
  }
}

class _DetailBody extends StatelessWidget {
  final CompanyInfo company;
  final GroupContact contact;
  final List<GroupLocation> locations;
  final List<CatalogHit> products;
  final Map<String, BiText> companyNames;

  const _DetailBody({
    required this.company,
    required this.contact,
    required this.locations,
    required this.products,
    required this.companyNames,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final locale = Localizations.localeOf(context).languageCode;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      children: [
        // Hero band — sector chip + name + tagline, on-primary like home.
        Container(
          color: scheme.primary,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: AdawyContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.onPrimary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    company.sector.byLocale(locale),
                    style: tt.labelMedium?.copyWith(color: scheme.onPrimary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  company.name.byLocale(locale),
                  style: tt.headlineMedium?.copyWith(color: scheme.onPrimary),
                ),
                const SizedBox(height: 8),
                Text(
                  company.tagline.byLocale(locale),
                  style: tt.bodyLarge?.copyWith(
                    color: scheme.onPrimary.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Story.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
          child: SectionHeader(title: str.groupDetailStory),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            company.about.byLocale(locale),
            style: tt.bodyMedium,
            textAlign: TextAlign.start,
          ),
        ),
        // Offerings — the section title itself comes from the content
        // (site voice), items are GlassCards.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SectionHeader(
            title: company.offeringsTitle.byLocale(locale),
            count: company.offerings.length,
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, o) in company.offerings.indexed) ...[
                if (i > 0) const SizedBox(height: 10),
                GlassCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_outline_rounded,
                        size: 18,
                        color: scheme.secondary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          o.byLocale(locale),
                          style: tt.bodyMedium,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        // Bundled imagery when the company has one (offline-first).
        if (company.imageAsset != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: ClipRRect(
              borderRadius: AppRadius.lgAll,
              child: Image.asset(
                company.imageAsset!,
                height: 180,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        // The company's own products (pack formats / shop shelf items).
        if (products.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: _CompanyProductsSection(
              products: products,
              companyNames: companyNames,
            ),
          ),
        ],
        // The company's own plants / sites (pack carries two).
        if (locations.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SectionHeader(
              title: str.groupDetailFactories,
              count: locations.length,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FactoriesStrip(locations: locations),
          ),
        ],
        // Share + contact band.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: OutlinedButton.icon(
            onPressed: () => launchExternal(
              'https://wa.me/?text=${Uri.encodeComponent('${company.name.byLocale(locale)} — ${company.url}')}',
            ),
            icon: const Icon(Icons.share_rounded),
            label: Text(str.groupShare),
          ),
        ),
        const SizedBox(height: 16),
        ContactFooter(contact: contact),
      ],
    );
  }
}
