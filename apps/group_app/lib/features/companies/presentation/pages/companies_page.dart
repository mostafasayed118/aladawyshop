import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/content/group_content_models.dart';
import '../../../../shared/widgets/async_status_view.dart';
import '../../../notifications/presentation/widgets/notifications_bell.dart';
import '../cubit/companies_cubit.dart';

/// Companies tab — the published ecosystem directory. Structural cap =
/// AdawyContentWidth; the grid is a LOCAL decision (SliverLayoutBuilder +
/// adawyGridDelegate, 2/3/4 per the RESPONSIVE_STANDARD). Detail opens with
/// context.push (HARD RULE 3).
class GroupCompaniesPage extends StatelessWidget {
  const GroupCompaniesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<CompaniesCubit>(
      create: (_) => GetIt.instance<CompaniesCubit>()..load(),
      child: const _CompaniesView(),
    );
  }
}

class _CompaniesView extends StatelessWidget {
  const _CompaniesView();

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(
        title: str.groupNavCompanies,
        actions: const [NotificationsBell()],
      ),
      body: BlocBuilder<CompaniesCubit, CompaniesState>(
        builder: (context, state) {
          final companies = state.status == CompaniesStatus.ready
              ? state.content!.companies
              : null;
          return AsyncStatusView(
            loading: state.status == CompaniesStatus.loading
                ? const Center(child: CircularProgressIndicator())
                : null,
            failureText: str.groupLoadError,
            failureStyle: Theme.of(context).textTheme.bodyLarge,
            onRetry: () => context.read<CompaniesCubit>().load(),
            ready: companies == null
                ? null
                : CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                        sliver: SliverToBoxAdapter(
                          child: SectionHeader(
                            title: str.groupCompaniesSection,
                            count: companies.length,
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        sliver: SliverToBoxAdapter(
                          child: Text(
                            str.groupCompaniesSub,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.all(16),
                        sliver: SliverLayoutBuilder(
                          builder: (context, constraints) => SliverGrid(
                            gridDelegate: adawyGridDelegate(
                              constraints.crossAxisExtent,
                              mobileColumns: 2,
                              tabletColumns: 3,
                              desktopColumns: 4,
                              childAspectRatio: 0.72,
                            ),
                            delegate: SliverChildBuilderDelegate(
                              (context, i) =>
                                  _CompanyGridCard(company: companies[i]),
                              childCount: companies.length,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          );
        },
      ),
    );
  }
}

class _CompanyGridCard extends StatelessWidget {
  final CompanyInfo company;

  const _CompanyGridCard({required this.company});

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return GlassCard(
      onTap: () => context.push('/company/${company.id}'),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Squeeze-proof per RESPONSIVE_STANDARD rule 3: the imagery is
          // Flexible — shorter cells squeeze the photo, never overflow.
          Flexible(
            child: Center(child: _CompanyArt(company: company)),
          ),
          const SizedBox(height: 8),
          Text(
            company.name.byLocale(locale),
            style: tt.titleSmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Text(
              company.sector.byLocale(locale),
              style: tt.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            company.tagline.byLocale(locale),
            style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// Bundled image when the company has one, themed icon otherwise
/// (offline-first — no network fetch anywhere in this app).
class _CompanyArt extends StatelessWidget {
  final CompanyInfo company;

  const _CompanyArt({required this.company});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final asset = company.imageAsset;
    if (asset == null) {
      return Icon(Icons.domain_rounded, size: 56, color: scheme.secondary);
    }
    return LayoutBuilder(
      builder: (context, constraints) => Image.asset(
        asset,
        fit: BoxFit.contain,
        // Decode at display size (cell width × DPR) — the bundled 600×600
        // webp masters decode full-size otherwise (PERF1 P-2).
        cacheWidth: _cacheWidth(context, constraints.maxWidth),
        errorBuilder: (_, _, _) =>
            Icon(Icons.domain_rounded, size: 56, color: scheme.secondary),
      ),
    );
  }

  /// Decode budget: layout width × DPR, clamped to the bundled masters'
  /// native 600px (house pattern — catalog product_card.dart).
  int _cacheWidth(BuildContext context, double width) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    if (!width.isFinite || !dpr.isFinite || dpr <= 0) return 600;
    return (width * dpr).round().clamp(1, 600);
  }
}
