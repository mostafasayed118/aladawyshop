import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/about/presentation/pages/about_page.dart';
import '../../features/admin/data/pack_admin_auth.dart';
import '../../features/admin/data/pack_admin_repository.dart';
import '../../features/admin/presentation/admin_quotes_screen.dart';
import '../../features/builder/data/pack_repository.dart';
import '../../features/builder/presentation/cubit/bag_builder_cubit.dart';
import '../../features/builder/presentation/pages/bag_builder_screen.dart';
import '../../features/catalog/presentation/pages/catalog_page.dart';
import '../../features/catalog/presentation/pages/product_detail_page.dart';
import '../../features/contact/data/contact_repository.dart';
import '../../features/contact/presentation/cubit/contact_cubit.dart';
import '../../features/contact/presentation/pages/contact_screen.dart';
import '../../features/home/presentation/pages/home_page.dart';
import '../../features/notifications/presentation/cubit/pack_notifications_cubit.dart';
import '../../features/notifications/presentation/pages/pack_notifications_page.dart';
import '../../injection.dart';
import '../data/mock_site_content.dart';

/// App shell: [AdawyBottomNav] over an IndexedStack (tab state kept).
/// Tabs: home, catalog, builder, about, contact. Detail screens (product)
/// and the admin console join as pushed routes.
///
/// Shared pushed-route transition: `pushTransition` from adawy_ui
/// (TASK ROUTER-UNIFY)  fade + upward slide, 250ms, used by every
/// secondary screen (detail, admin) so pushes feel one voice.

/// ONBOARDING-S2c: versioned seen-flag  app-owned key over core's
/// [SharedPrefsStore] (fail-closed: null on fresh install or plugin-less
/// environment). main() reads before the router exists; the route's onDone
/// writes. Bump [kOnboardingVersion] to re-show once per install.
const kOnboardingVersion = 1;
final onboardingVersionStore = SharedPrefsStore.ofInt(
  'pack_onboarding_version',
);

/// The three onboarding slide icons  app-side constants (icons are NOT
/// l10n; copy comes from the l10n extension).
const _onboardingSlideIcons = [
  Icons.factory_rounded,
  Icons.layers_rounded,
  Icons.verified_rounded,
];

/// Factory function, not a global: each PackApp owns its own GoRouter so
/// navigation state never leaks between instances (widget tests included).
GoRouter buildPackRouter({bool onboardingPending = false}) => GoRouter(
  // ONBOARDING-S2c: cold entry (root boot only  go_router gives the
  // platform deep link precedence over initialLocation) with an unwritten
  // seen-version (decided in main() before the router exists) boots at
  // /onboarding; onDone writes the version and lands /home.
  initialLocation: onboardingPending ? '/onboarding' : '/home',
  routes: [
    GoRoute(
      path: '/onboarding',
      builder: (ctx, _) => AdawyOnboardingPage(
        slides: [
          for (final (i, slide) in PackStrings(
            ctx.str,
          ).onboardingSlides.indexed)
            AdawyOnboardingSlide(
              title: slide.$1,
              body: slide.$2,
              icon: _onboardingSlideIcons[i],
            ),
        ],
        onDone: () {
          unawaited(onboardingVersionStore.write(kOnboardingVersion));
          ctx.go('/home');
        },
      ),
    ),
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => _PackShell(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/home', builder: (_, _) => const PackHomePage()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/catalog',
              builder: (_, _) => const CatalogPage(),
              routes: [
                GoRoute(
                  path: ':slug',
                  pageBuilder: (_, s) => pushTransition(
                    s,
                    ProductDetailPage(slug: s.pathParameters['slug']!),
                  ),
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/builder',
              builder: (_, s) => BlocProvider(
                create: (_) => BagBuilderCubit(
                  repo: sl.isRegistered<PackRepository>()
                      ? sl<PackRepository>()
                      : null,
                )..applyProduct(s.uri.queryParameters['from']),
                child: const BagBuilderScreen(),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/about', builder: (_, _) => const AboutPage()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/contact',
              builder: (_, _) => BlocProvider(
                create: (_) => ContactCubit(
                  repo: sl.isRegistered<ContactRepository>()
                      ? sl<ContactRepository>()
                      : null,
                ),
                child: const ContactScreen(),
              ),
            ),
          ],
        ),
      ],
    ),
    // Pushed FULL-SCREEN over the shell (outside the branches): the admin
    // console is a secondary screen, not a public nav destination.
    GoRoute(
      path: '/admin',
      pageBuilder: (_, s) => pushTransition(
        s,
        AdminQuotesScreen(
          repo: sl<PackAdminRepository>(),
          auth: sl<PackAdminAuth>(),
        ),
      ),
    ),
    // NOTIF 2B-2: the admin notification center  pushed TOP-LEVEL too
    // (the /admin precedent, not a shell branch), riding the SAME app-level
    // cubit singleton the About bell shares (BlocProvider.value over the
    // get_it lazySingleton).
    GoRoute(
      path: '/notifications',
      pageBuilder: (_, s) => pushTransition(
        s,
        BlocProvider.value(
          value: sl<PackNotificationsCubit>(),
          child: const PackNotificationsPage(),
        ),
      ),
    ),
    // PRIVACY-1: the shared privacy policy (draft copy)  pushed FULL-SCREEN
    // (the /admin precedent). Contact values ride the pack's public
    // site-content constants (mock_site_content.dart  mirrored on About).
    GoRoute(
      path: '/privacy',
      pageBuilder: (_, s) => pushTransition(
        s,
        PrivacyPage(
          companyName: 'Aladawy Pack',
          contactEmail: packContact.email,
          phone: packContact.phone,
        ),
      ),
    ),
  ],
  // TASK 34-S8 shape (shop): unknown routes used to land on a bare '404' —
  // localized guidance with a way home now (shared AdawyNotFoundView).
  errorBuilder: (context, _) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(title: str.packNavHome),
      body: AdawyNotFoundView(
        message: str.packNoResults,
        actionLabel: str.packNavHome,
        onAction: () => context.go('/home'),
      ),
    );
  },
);

class _PackShell extends StatelessWidget {
  final StatefulNavigationShell shell;
  const _PackShell({required this.shell});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      // IMP-5a: the shell's branch signal rides ABOVE the kept-alive branch
      // container so hidden-branch descendants (the partners marquee) can
      // idle. Same index the nav bar reads; the shell rebuilds on every
      // branch switch, so the scope value follows for free.
      body: ActiveBranchScope(
        activeBranchIndex: shell.currentIndex,
        child: shell,
      ),
      bottomNavigationBar: AdawyBottomNav(
        currentIndex: shell.currentIndex,
        onTap: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: [
          AdawyNavDestination(
            icon: Icons.home_outlined,
            selectedIcon: Icons.home_rounded,
            label: str.packNavHome,
          ),
          AdawyNavDestination(
            icon: Icons.inventory_2_outlined,
            selectedIcon: Icons.inventory_2_rounded,
            label: str.packNavCatalog,
          ),
          AdawyNavDestination(
            icon: Icons.tune_outlined,
            selectedIcon: Icons.tune_rounded,
            label: str.packNavBuilder,
          ),
          AdawyNavDestination(
            icon: Icons.info_outline_rounded,
            selectedIcon: Icons.info_rounded,
            label: str.packNavAbout,
          ),
          AdawyNavDestination(
            icon: Icons.mail_outline_rounded,
            selectedIcon: Icons.mail_rounded,
            label: str.packNavContact,
          ),
        ],
      ),
    );
  }
}
