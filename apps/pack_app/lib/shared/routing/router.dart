import 'package:adawy_l10n/l10n_x.dart';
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
import '../../injection.dart';

/// App shell: bottom NavigationBar over an IndexedStack (tab state kept).
/// Tabs: home, catalog, builder, about, contact. Detail screens (product)
/// and the admin console join as pushed routes.
///
/// Shared pushed-route transition: fade + gentle upward slide, 250ms —
/// used by every secondary screen (detail, admin) so pushes feel one voice.
CustomTransitionPage<void> _pushTransition(GoRouterState s, Widget child) =>
    CustomTransitionPage<void>(
      key: s.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 250),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      transitionsBuilder: (_, animation, _, child) {
        final curved =
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.03),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );

/// Factory function, not a global: each PackApp owns its own GoRouter so
/// navigation state never leaks between instances (widget tests included).
GoRouter buildPackRouter() => GoRouter(
  initialLocation: '/home',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => _PackShell(shell: shell),
      branches: [
        StatefulShellBranch(routes: [
          GoRoute(path: '/home', builder: (_, _) => const PackHomePage()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: '/catalog',
            builder: (_, _) => const CatalogPage(),
            routes: [
              GoRoute(
                path: ':slug',
                pageBuilder: (_, s) => _pushTransition(
                  s,
                  ProductDetailPage(slug: s.pathParameters['slug']!),
                ),
              ),
            ],
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: '/builder',
            builder: (_, s) => BlocProvider(
              create: (_) => BagBuilderCubit(
                repo: sl.isRegistered<PackRepository>() ? sl<PackRepository>() : null,
              )..applyProduct(s.uri.queryParameters['from']),
              child: const BagBuilderScreen(),
            ),
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/about', builder: (_, _) => const AboutPage()),
        ]),
        StatefulShellBranch(routes: [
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
        ]),
      ],
    ),
    // Pushed FULL-SCREEN over the shell (outside the branches): the admin
    // console is a secondary screen, not a public nav destination.
    GoRoute(
      path: '/admin',
      pageBuilder: (_, s) =>
          _pushTransition(
              s,
              AdminQuotesScreen(
                repo: sl<PackAdminRepository>(),
                auth: sl<PackAdminAuth>(),
              )),
    ),
  ],
  errorBuilder: (_, _) => const Scaffold(body: Center(child: Text('404'))),
);
class _PackShell extends StatelessWidget {
  final StatefulNavigationShell shell;
  const _PackShell({required this.shell});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) => shell.goBranch(
          i,
          initialLocation: i == shell.currentIndex,
        ),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home_rounded), label: str.packNavHome),
          NavigationDestination(icon: const Icon(Icons.inventory_2_outlined), selectedIcon: const Icon(Icons.inventory_2_rounded), label: str.packNavCatalog),
          NavigationDestination(icon: const Icon(Icons.tune_outlined), selectedIcon: const Icon(Icons.tune_rounded), label: str.packNavBuilder),
          NavigationDestination(icon: const Icon(Icons.info_outline_rounded), selectedIcon: const Icon(Icons.info_rounded), label: str.packNavAbout),
          NavigationDestination(icon: const Icon(Icons.mail_outline_rounded), selectedIcon: const Icon(Icons.mail_rounded), label: str.packNavContact),
        ],
      ),
    );
  }
}
