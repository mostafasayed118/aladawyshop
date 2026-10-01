import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/catalog/presentation/pages/pack_product_detail_page.dart';
import '../../features/catalog/presentation/pages/shop_item_detail_page.dart';
import '../../features/chat/presentation/pages/chat_page.dart';
import '../../features/companies/presentation/pages/companies_page.dart';
import '../../features/companies/presentation/pages/company_detail_page.dart';
import '../../features/home/presentation/pages/home_page.dart';
import '../../features/search/presentation/pages/search_page.dart';

/// Factory function, not a global: each GroupApp owns its own GoRouter so
/// navigation state never leaks between instances (widget tests included).
/// 3 shell branches — Home / Companies / Chat — plus pushed routes:
/// company detail (/company/:id), unified product detail
/// (/product/:companyId/:slug) and search (/search). Detail = push, tab
/// switches = go — HARD RULE 3. Deep links (adawy://app/...) land on these
/// same paths — see deep_links.dart.
GoRouter buildGroupRouter() => GoRouter(
      initialLocation: '/home',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => _GroupShell(shell: shell),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(path: '/home', builder: (_, _) => const GroupHomePage()),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                  path: '/companies',
                  builder: (_, _) => const GroupCompaniesPage()),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/chat', builder: (_, _) => const GroupChatPage()),
            ]),
          ],
        ),
        // Pushed full-screen on top of the shell (pack's /catalog/:slug
        // precedent) — back returns to the tab it was opened from.
        GoRoute(
          path: '/company/:id',
          pageBuilder: (_, state) => _pushTransition(
            state,
            CompanyDetailPage(companyId: state.pathParameters['id']!),
          ),
        ),
        GoRoute(
          path: '/product/:companyId/:slug',
          pageBuilder: (_, state) {
            final companyId = state.pathParameters['companyId']!;
            final slug = state.pathParameters['slug']!;
            return _pushTransition(
              state,
              switch (companyId) {
                'pack' => PackProductDetailPage(slug: slug),
                'supplies' => ShopItemDetailPage(code: slug),
                _ => const _UnknownProductView(),
              },
            );
          },
        ),
        GoRoute(
          path: '/search',
          pageBuilder: (_, state) =>
              _pushTransition(state, const SearchPage()),
        ),
      ],
      errorBuilder: (_, _) =>
          const Scaffold(body: Center(child: Text('404'))),
    );

/// Unknown tenant in a product deep link — same plain 404 as the router's
/// errorBuilder (content-less, no lookup to hang on).
class _UnknownProductView extends StatelessWidget {
  const _UnknownProductView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AdawyAppBar(title: context.str.groupNavCompanies),
      body: const Center(child: Text('404')),
    );
  }
}

/// Shared pushed-route transition (pack phase-6): fade + 3% up slide, 250ms.
CustomTransitionPage<void> _pushTransition(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 250),
    reverseTransitionDuration: const Duration(milliseconds: 250),
    transitionsBuilder: (_, animation, _, child) => FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.03),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut)),
        child: child,
      ),
    ),
  );
}

class _GroupShell extends StatelessWidget {
  final StatefulNavigationShell shell;
  const _GroupShell({required this.shell});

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
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: str.groupNavHome,
          ),
          NavigationDestination(
            icon: const Icon(Icons.apartment_outlined),
            selectedIcon: const Icon(Icons.apartment_rounded),
            label: str.groupNavCompanies,
          ),
          NavigationDestination(
            icon: const Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: const Icon(Icons.chat_bubble_rounded),
            label: str.groupNavChat,
          ),
        ],
      ),
    );
  }
}
