import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/about/presentation/pages/about_page.dart';
import '../../features/builder/presentation/pages/builder_page.dart';
import '../../features/catalog/presentation/pages/catalog_page.dart';
import '../../features/home/presentation/pages/home_page.dart';

/// App shell: bottom NavigationBar over an IndexedStack (tab state kept).
/// Tabs: home, catalog, builder, about. The product detail screen joins as
/// a pushed route under /catalog in the catalog commit.
///
/// Factory function, not a global: each PrintApp owns its own GoRouter so
/// navigation state never leaks between instances (widget tests included).
GoRouter buildPrintRouter() => GoRouter(
  initialLocation: '/home',
  routes: [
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
            GoRoute(path: '/catalog', builder: (_, _) => const CatalogPage()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/builder', builder: (_, _) => const BuilderPage()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/about', builder: (_, _) => const AboutPage()),
          ],
        ),
      ],
    ),
  ],
);

class _PrintShell extends StatelessWidget {
  final StatefulNavigationShell shell;
  const _PrintShell({required this.shell});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: str.printNavHome,
          ),
          NavigationDestination(
            icon: const Icon(Icons.print_outlined),
            selectedIcon: const Icon(Icons.print_rounded),
            label: str.printNavCatalog,
          ),
          NavigationDestination(
            icon: const Icon(Icons.tune_outlined),
            selectedIcon: const Icon(Icons.tune_rounded),
            label: str.printNavBuilder,
          ),
          NavigationDestination(
            icon: const Icon(Icons.info_outline_rounded),
            selectedIcon: const Icon(Icons.info_rounded),
            label: str.printNavAbout,
          ),
        ],
      ),
    );
  }
}
