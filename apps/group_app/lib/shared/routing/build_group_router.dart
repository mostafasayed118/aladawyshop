import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/cubit/chat_auth_cubit.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/signup_page.dart';
import '../../features/catalog/presentation/pages/pack_product_detail_page.dart';
import '../../features/catalog/presentation/pages/shop_item_detail_page.dart';
import '../../features/chat/presentation/pages/chat_page.dart';
import '../../features/chat/presentation/pages/chat_thread_page.dart';
import '../../features/companies/presentation/pages/companies_page.dart';
import '../../features/companies/presentation/pages/company_detail_page.dart';
import '../../features/home/presentation/pages/home_page.dart';
import '../../features/search/presentation/pages/search_page.dart';
import '../../injection.dart';

/// Factory function, not a global: each GroupApp owns its own GoRouter so
/// navigation state never leaks between instances (widget tests included).
/// 3 shell branches — Home / Companies / Chat — plus pushed routes:
/// company detail (/company/:id), unified product detail
/// (/product/:companyId/:slug) and search (/search). Detail = push, tab
/// switches = go — HARD RULE 3. G4a adds pushed /auth/login + /auth/signup
/// (customer auth, no gate layers). Deep links (adawy://app/...) land on these
/// same paths — see deep_links.dart.
GoRouter buildGroupRouter() => GoRouter(
  initialLocation: '/home',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => _GroupShell(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/home', builder: (_, _) => const GroupHomePage()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/companies',
              builder: (_, _) => const GroupCompaniesPage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/chat', builder: (_, _) => const GroupChatPage()),
          ],
        ),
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
        return _pushTransition(state, switch (companyId) {
          'pack' => PackProductDetailPage(slug: slug),
          'supplies' => ShopItemDetailPage(code: slug),
          _ => const _UnknownProductView(),
        });
      },
    ),
    GoRoute(
      path: '/search',
      pageBuilder: (_, state) => _pushTransition(state, const SearchPage()),
    ),
    // G4c inbox thread — pushed full-screen on top of the shell (read
    // path; back returns to the chat tab).
    GoRoute(
      path: '/chat/thread/:id',
      pageBuilder: (_, state) => _pushTransition(
        state,
        ChatThreadPage(conversationId: state.pathParameters['id']!),
      ),
    ),
    // G4a customer auth — pushed full-screen on top of the shell.
    GoRoute(
      path: '/auth/login',
      pageBuilder: (_, state) => _pushTransition(state, const GroupLoginPage()),
    ),
    GoRoute(
      path: '/auth/signup',
      pageBuilder: (_, state) =>
          _pushTransition(state, const GroupSignupPage()),
    ),
  ],
  errorBuilder: (_, _) => const Scaffold(body: Center(child: Text('404'))),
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

  static const _chatBranchIndex = 2;

  /// G4a scope 3: tapping the Chat tab while signed out greets the user with
  /// the auth bottom sheet. The tap is the precise trigger moment — the chat
  /// page's own listeners can't distinguish "user arrived on the tab" from
  /// "IndexedStack pre-built the branch at app start". bootstrap() is
  /// idempotent (settles instantly when already resolved), so awaiting it
  /// here closes the race where the branch was built lazily by this very tap.
  void _onDestinationSelected(BuildContext context, int i) {
    shell.goBranch(i, initialLocation: i == shell.currentIndex);
    if (i == _chatBranchIndex) {
      unawaited(() async {
        final cubit = sl<ChatAuthCubit>();
        await cubit.bootstrap();
        if (cubit.state.status == ChatAuthStatus.signedOut && context.mounted) {
          _showAuthSheet(context);
        }
      }());
    }
  }

  void _showAuthSheet(BuildContext context) {
    final str = context.str;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                str.groupAuthSignedOutTitle,
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                str.groupAuthSignedOutBody,
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  context.push('/auth/login');
                },
                child: Text(str.groupAuthLoginCta),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  context.push('/auth/signup');
                },
                child: Text(str.groupAuthCreateAccountCta),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) => _onDestinationSelected(context, i),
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
