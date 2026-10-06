import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../shared/content/group_content_models.dart';

/// Horizontal preview strip of the group's companies (mobile). A card tap
/// opens the pushed company-detail route; the section action jumps to the
/// Companies tab (tab switch = context.go — HARD RULE 3).
class CompaniesStrip extends StatelessWidget {
  final List<CompanyInfo> companies;

  const CompaniesStrip({super.key, required this.companies});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final subsidiaries = companies.where((c) => c.id != 'group').toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: str.groupCompaniesSection,
          count: subsidiaries.length,
          action: str.groupViewCompanies,
          onAction: () => context.go('/companies'),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            context.str.groupCompaniesSub,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        SizedBox(
          height: 200,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 12),
            scrollDirection: Axis.horizontal,
            itemCount: subsidiaries.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) {
              final c = subsidiaries[i];
              return _CompanyStripCard(company: c);
            },
          ),
        ),
      ],
    );
  }
}

class _CompanyStripCard extends StatelessWidget {
  final CompanyInfo company;

  const _CompanyStripCard({required this.company});

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return GlassCard(
      onTap: () => context.push('/company/${company.id}'),
      padding: const EdgeInsets.all(12),
      child: SizedBox(
        width: 200,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _CompanyBadge(company: company, size: 44),
            const Spacer(),
            Text(
              company.name.byLocale(locale),
              style: tt.titleSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              company.sector.byLocale(locale),
              style: tt.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared company avatar: the bundled product image when the company has
/// one (pack / supplies), otherwise a themed sector icon — never a network
/// fetch (offline-first).
class _CompanyBadge extends StatelessWidget {
  final CompanyInfo company;
  final double size;

  const _CompanyBadge({required this.company, required this.size});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final asset = company.imageAsset;
    Widget inner;
    if (asset != null) {
      inner = ClipRRect(
        borderRadius: BorderRadius.circular(size / 2),
        child: Image.asset(
          asset,
          width: size,
          height: size,
          fit: BoxFit.cover,
          // Decode at display size (badge size × DPR) — the bundled 600×600
          // webp masters decode full-size otherwise (PERF1 P-2).
          cacheWidth: _cacheWidth(context),
          errorBuilder: (_, _, _) => _fallback(scheme),
        ),
      );
    } else {
      inner = _fallback(scheme);
    }
    return inner;
  }

  /// Decode budget: display size × DPR, clamped to the bundled masters'
  /// native 600px (house pattern — catalog product_card.dart).
  int _cacheWidth(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    if (!dpr.isFinite || dpr <= 0) return 600;
    return (size * dpr).round().clamp(1, 600);
  }

  Widget _fallback(ColorScheme scheme) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [scheme.secondary, scheme.tertiary],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(size / 2),
    ),
    child: Icon(
      Icons.domain_rounded,
      size: size * 0.5,
      color: scheme.onPrimary,
    ),
  );
}
