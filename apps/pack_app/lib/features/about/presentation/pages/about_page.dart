import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pack_app/shared/data/pack_asset_prefixes.dart';

import '../../../../shared/data/mock_data.dart';
import '../../../../shared/domain/pack_models.dart';

/// About tab — mirrors aladawypack.com/about: the 1971 story, vision,
/// four ISO certifications, leadership + management, the nine USPs,
/// plant footprint, export markets and direct contact.
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final locale = Localizations.localeOf(context).languageCode;
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AdawyAppBar(title: str.packNavAbout),
      // Long-form page — capped at the wide breakpoint instead of stretching.
      body: AdawyContentWidth(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Story
              SectionHeader(title: str.packAboutStoryTitle),
              const SizedBox(height: 8),
              Text(str.packAboutStoryP1, style: tt.bodyMedium),
              const SizedBox(height: 8),
              Text(str.packAboutStoryP2, style: tt.bodyMedium),
              const SizedBox(height: 16),
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      str.packAboutVisionLabel,
                      style: tt.labelMedium?.copyWith(
                        color: Theme.of(context).colorScheme.secondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(str.packAboutVision, style: tt.titleMedium),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ISO certifications
              SectionHeader(
                title: str.packIsoSection,
                count: str.packCerts.length,
              ),
              const SizedBox(height: 4),
              Text(str.packIsoSub, style: tt.bodySmall),
              const SizedBox(height: 10),
              AdawyGrid(
                mobileColumns: 2,
                tabletColumns: 3,
                desktopColumns: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 2.0,
                children: [
                  for (final (code, label) in str.packCerts)
                    GlassCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Flexible, not bare: grid cells shrink as columns
                          // grow (2/3) — the card truncates instead of
                          // overflowing (flutter_test AHEM worst case).
                          Flexible(
                            child: Text(
                              code,
                              style: tt.titleSmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.ltr,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              label,
                              style: tt.labelSmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 24),

              // Nine USPs
              SectionHeader(
                title: str.packUspSection,
                count: str.packUsps.length,
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < str.packUsps.length; i++)
                _UspCard(
                  index: i + 1,
                  title: str.packUsps[i].$1,
                  body: str.packUsps[i].$2,
                ),
              const SizedBox(height: 24),

              // Leadership + management
              SectionHeader(title: str.packLeadershipSection),
              const SizedBox(height: 10),
              for (final person in leadership)
                _PersonCard(person: person, locale: locale),
              const SizedBox(height: 16),
              SectionHeader(title: str.packManagementSection),
              const SizedBox(height: 10),
              for (final person in management)
                _PersonCard(person: person, locale: locale),
              const SizedBox(height: 24),

              // Footprint + export
              SectionHeader(title: str.packPlantsSection),
              const SizedBox(height: 10),
              for (final (name, sub) in str.packPlants)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GlassCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.factory_rounded,
                          size: 22,
                          color: Theme.of(context).colorScheme.secondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(name, style: tt.titleSmall)),
                        Text(
                          sub,
                          style: tt.labelSmall?.copyWith(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              SectionHeader(title: str.packExportSection),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final market in str.packExportMarkets)
                    Chip(
                      label: Text(market),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 24),

              // Direct contact (data from the site footer)
              SectionHeader(title: str.packContactSection),
              const SizedBox(height: 10),
              GlassCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ContactRow(
                      icon: Icons.phone_rounded,
                      label: packContact.phone,
                    ),
                    const SizedBox(height: 8),
                    _ContactRow(
                      icon: Icons.alternate_email_rounded,
                      label: packContact.email,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text(
                str.packFooterTagline,
                style: tt.bodySmall,
                textAlign: TextAlign.center,
              ),
              // Discreet demo entry to the admin console (pushed full-screen).
              TextButton(
                onPressed: () => context.push('/admin'),
                child: Text(str.packAdminEntry, style: tt.bodySmall),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UspCard extends StatelessWidget {
  final int index;
  final String title;
  final String body;
  const _UspCard({
    required this.index,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 13,
              backgroundColor: scheme.secondary,
              child: Text(
                '$index',
                style: tt.labelSmall?.copyWith(color: scheme.onSecondary),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: tt.titleSmall),
                  const SizedBox(height: 4),
                  Text(
                    body,
                    style: tt.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonCard extends StatelessWidget {
  final Person person;
  final String locale;
  const _PersonCard({required this.person, required this.locale});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            if (person.imageUrl != null)
              CircleAvatar(
                radius: 24,
                backgroundImage: AdawyProductImage.providerFor(
                  person.imageUrl!,
                  PackAssetPrefixes.table,
                ),
                onBackgroundImageError: (_, _) {},
              )
            else
              CircleAvatar(
                radius: 24,
                backgroundColor: scheme.surfaceContainerHighest,
                child: Icon(
                  Icons.person_rounded,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(person.name(locale), style: tt.titleSmall),
                  Text(
                    person.role(locale),
                    style: tt.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  final IconData icon;
  final String label;
  const _ContactRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 20, color: scheme.secondary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: tt.bodyMedium,
            textDirection: TextDirection.ltr,
          ),
        ),
      ],
    );
  }
}
