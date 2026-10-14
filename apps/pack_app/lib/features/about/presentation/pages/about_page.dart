import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:pack_app/shared/data/pack_asset_prefixes.dart';

import '../../../../injection.dart';
import '../../../../shared/data/mock_data.dart';
import '../../../../shared/domain/pack_models.dart';
import '../../../notifications/presentation/cubit/pack_notifications_cubit.dart';
import '../../../notifications/presentation/widgets/pack_notifications_bell.dart';

part 'about_page_cards.dart';

/// About tab  mirrors aladawypack.com/about: the 1971 story, vision,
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
      appBar: AdawyAppBar(
        title: str.packNavAbout,
        // NOTIF 2B-2: the notifications bell lives HERE (About), not on
        // home  this page hosts the admin console's discreet entry
        // (packAdminEntry → /admin below), so it is the admin's surface;
        // home is the public marketing page. Guard: tests compose PackApp
        // without initDI (router's PackRepository precedent)  a
        // unregistered locator renders nothing, the real app always has
        // the registration. The bell itself renders nothing while
        // signed-out (its own cubit posture).
        actions: [
          if (sl.isRegistered<PackNotificationsCubit>())
            BlocProvider.value(
              value: sl<PackNotificationsCubit>(),
              child: const PackNotificationsBell(),
            ),
        ],
      ),
      // Long-form page  capped at the wide breakpoint instead of stretching.
      body: AdawyContentWidth(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
                    _SolidCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Flexible, not bare: grid cells shrink as columns
                          // grow (2/3)  the card truncates instead of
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

              SectionHeader(
                title: str.packUspSection,
                count: str.packUsps.length,
              ),
              const SizedBox(height: 10),
              // PERF2: ONE blur for the whole USP + persons area  the
              // per-card glass moved to this section wrapper; the cards
              // inside are solid (_SolidCard). Glass identity stays on
              // this wrapper + the story card + the nav blur.
              _UspSectionGlass(
                children: [
                  for (var i = 0; i < str.packUsps.length; i++)
                    _UspCard(
                      index: i + 1,
                      title: str.packUsps[i].$1,
                      body: str.packUsps[i].$2,
                    ),
                  const SizedBox(height: 16),
                  SectionHeader(title: str.packLeadershipSection),
                  const SizedBox(height: 10),
                  for (final person in leadership)
                    _PersonCard(person: person, locale: locale),
                  const SizedBox(height: 16),
                  SectionHeader(title: str.packManagementSection),
                  const SizedBox(height: 10),
                  for (final person in management)
                    _PersonCard(person: person, locale: locale),
                ],
              ),
              const SizedBox(height: 24),

              SectionHeader(title: str.packPlantsSection),
              const SizedBox(height: 10),
              for (final (name, sub) in str.packPlants)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _SolidCard(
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
              _SolidCard(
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
              // PRIVACY-1: the shared privacy policy (same discreet-entry
              // shape; pushed full-screen via the top-level /privacy route).
              TextButton(
                onPressed: () => context.push('/privacy'),
                child: Text(str.privacyTitle, style: tt.bodySmall),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
