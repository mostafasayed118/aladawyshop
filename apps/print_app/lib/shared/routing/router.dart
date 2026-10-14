import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/about/presentation/pages/about_page.dart';
import '../../features/admin/data/print_admin_auth.dart';
import '../../features/admin/data/print_admin_repository.dart';
import '../../features/admin/presentation/admin_quotes_screen.dart';
import '../../features/builder/data/print_quote_repository.dart';
import '../../features/builder/presentation/cubit/print_quote_cubit.dart';
import '../../features/builder/presentation/pages/print_builder_screen.dart';
import '../../features/catalog/presentation/pages/catalog_page.dart';
import '../../features/catalog/presentation/pages/product_detail_page.dart';
import '../../features/home/presentation/pages/home_page.dart';
import '../../features/notifications/presentation/cubit/print_notifications_cubit.dart';
import '../../features/notifications/presentation/pages/print_notifications_page.dart';
import '../../injection.dart';

/// App shell: [AdawyBottomNav] over an IndexedStack (tab state kept).
/// Tabs: home, catalog, builder, about. Product detail joins as a pushed
/// route under /catalog; unknown slugs render the localized not-found view.
///
/// ONBOARDING-S2c: versioned seen-flag  app-owned key over core's
/// [SharedPrefsStore] (fail-closed: null on fresh install or plugin-less
/// environment). main() reads before the router exists; the route's onDone
/// writes. Bump [kOnboardingVersion] to re-show once per install.
const kOnboardingVersion = 1;
final onboardingVersionStore = SharedPrefsStore.ofInt(
  'print_onboarding_version',
);

/// The three onboarding slide icons  app-side constants (icons are NOT
/// l10n; copy comes from the l10n extension).
const _onboardingSlideIcons = [
  Icons.print_rounded,
  Icons.tune_rounded,
  Icons.local_shipping_rounded,
];

/// Factory function, not a global: each PrintApp owns its own GoRouter so
/// navigation state never leaks between instances (widget tests included).
GoRouter buildPrintRouter({bool onboardingPending = false}) => GoRouter(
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
          for (final (i, slide) in PrintStrings(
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
      builder: (_, _, shell) => _PrintShell(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/home', builder: (_, _) => const PrintHomePage()),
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
                create: (_) => PrintQuoteCubit(
                  repo: sl.isRegistered<PrintQuoteRepository>()
                      ? sl<PrintQuoteRepository>()
                      : null,
                )..applyProduct(s.uri.queryParameters['from']),
                child: const PrintBuilderScreen(),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/about', builder: (_, _) => const AboutPage()),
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
        PrintAdminQuotesScreen(
          repo: sl<PrintAdminRepository>(),
          auth: sl<PrintAdminAuth>(),
        ),
      ),
    ),
    // NOTIF 2B-3: the admin notification center  pushed TOP-LEVEL too
    // (the /admin precedent, not a shell branch), riding the SAME app-level
    // cubit singleton the About bell shares (BlocProvider.value over the
    // get_it lazySingleton).
    GoRoute(
      path: '/notifications',
      pageBuilder: (_, s) => pushTransition(
        s,
        BlocProvider.value(
          value: sl<PrintNotificationsCubit>(),
          child: const PrintNotificationsPage(),
        ),
      ),
    ),
    // PRIVACY-2: the shared privacy policy (draft copy)  pushed FULL-SCREEN
    // (the /admin precedent). Owner-provided public contact (in-brief).
    GoRoute(
      path: '/privacy',
      pageBuilder: (_, s) => pushTransition(
        s,
        const PrivacyPage(
          companyName: 'Aladawy Print',
          contactEmail: 'info@aladawyprint.com',
        ),
      ),
    ),
  ],
  // TASK 34-S8 shape (shop): unknown routes never land on a bare '404' —
  // localized guidance with a way home (shared AdawyNotFoundView).
  errorBuilder: (context, _) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(title: str.printNavHome),
      body: AdawyNotFoundView(
        message: str.printNoResults,
        actionLabel: str.printNavHome,
        onAction: () => context.go('/home'),
      ),
    );
  },
);

class _PrintShell extends StatelessWidget {
  final StatefulNavigationShell shell;
  const _PrintShell({required this.shell});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      body: shell,
      bottomNavigationBar: AdawyBottomNav(
        currentIndex: shell.currentIndex,
        onTap: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: [
          AdawyNavDestination(
            icon: Icons.home_outlined,
            selectedIcon: Icons.home_rounded,
            label: str.printNavHome,
          ),
          AdawyNavDestination(
            icon: Icons.print_outlined,
            selectedIcon: Icons.print_rounded,
            label: str.printNavCatalog,
          ),
          AdawyNavDestination(
            icon: Icons.tune_outlined,
            selectedIcon: Icons.tune_rounded,
            label: str.printNavBuilder,
          ),
          AdawyNavDestination(
            icon: Icons.info_outline_rounded,
            selectedIcon: Icons.info_rounded,
            label: str.printNavAbout,
          ),
        ],
      ),
    );
  }
}
