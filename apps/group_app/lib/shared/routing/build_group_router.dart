import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/cubit/chat_auth_cubit.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/signup_page.dart';
import '../../features/catalog/presentation/pages/pack_product_detail_page.dart';
import '../../features/catalog/presentation/pages/shop_item_detail_page.dart';
import '../../features/chat/data/chat_cache.dart';
import '../../features/chat/presentation/pages/chat_page.dart';
import '../../features/chat/presentation/pages/chat_thread_page.dart';
import '../../features/companies/presentation/pages/companies_page.dart';
import '../../features/companies/presentation/pages/company_detail_page.dart';
import '../../features/home/presentation/pages/home_page.dart';
import '../../features/notifications/presentation/pages/notifications_page.dart';
import '../../features/search/presentation/pages/search_page.dart';
import '../../injection.dart';
import '../widgets/auth_gate_sheet.dart';

/// ONBOARDING-S2c: versioned seen-flag  app-owned key over core's
/// [SharedPrefsStore] (fail-closed: null on fresh install or plugin-less
/// environment). main() reads before the router exists; the route's onDone
/// writes. Bump [kOnboardingVersion] to re-show once per install.
const kOnboardingVersion = 1;
final onboardingVersionStore = SharedPrefsStore.ofInt(
  'group_onboarding_version',
);

/// The three onboarding slide icons  app-side constants (icons are NOT
/// l10n; copy comes from the l10n extension).
const _onboardingSlideIcons = [
  Icons.hub_rounded,
  Icons.chat_bubble_rounded,
  Icons.apartment_rounded,
];

/// Factory function, not a global: each GroupApp owns its own GoRouter so
/// navigation state never leaks between instances (widget tests included).
/// 3 shell branches  Home / Companies / Chat  plus pushed routes:
/// company detail (/company/:id), unified product detail
/// (/product/:companyId/:slug) and search (/search). Detail = push, tab
/// switches = go  HARD RULE 3. G4a adds pushed /auth/login + /auth/signup
/// (customer auth, no gate layers).
GoRouter buildGroupRouter({bool onboardingPending = false}) => GoRouter(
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
          for (final (i, slide) in GroupStrings(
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
    // precedent)  back returns to the tab it was opened from.
    GoRoute(
      path: '/company/:id',
      pageBuilder: (_, state) => pushTransition(
        state,
        CompanyDetailPage(companyId: state.pathParameters['id']!),
      ),
    ),
    GoRoute(
      path: '/product/:companyId/:slug',
      pageBuilder: (_, state) {
        final companyId = state.pathParameters['companyId']!;
        final slug = state.pathParameters['slug']!;
        return pushTransition(state, switch (companyId) {
          'pack' => PackProductDetailPage(slug: slug),
          'supplies' => ShopItemDetailPage(code: slug),
          _ => const _UnknownProductView(),
        });
      },
    ),
    GoRoute(
      path: '/search',
      pageBuilder: (_, state) => pushTransition(state, const SearchPage()),
    ),
    // G4c inbox thread  pushed full-screen on top of the shell (read
    // path; back returns to the chat tab).
    GoRoute(
      path: '/chat/thread/:id',
      pageBuilder: (_, state) => pushTransition(
        state,
        ChatThreadPage(conversationId: state.pathParameters['id']!),
      ),
    ),
    // NOTIF 2B-1: the notification center  a TOP-LEVEL pushed route
    // (full-screen: the bottom nav stays behind; back returns to the tab
    // it was opened from) reading the app-level NotificationsCubit
    // provided above the router (app.dart).
    GoRoute(
      path: '/notifications',
      pageBuilder: (_, state) =>
          pushTransition(state, const NotificationsPage()),
    ),
    // G4a customer auth  pushed full-screen on top of the shell.
    GoRoute(
      path: '/auth/login',
      pageBuilder: (_, state) => pushTransition(state, const GroupLoginPage()),
    ),
    GoRoute(
      path: '/auth/signup',
      pageBuilder: (_, state) => pushTransition(state, const GroupSignupPage()),
    ),
    // PRIVACY-1: the shared privacy policy (draft copy)  pushed FULL-SCREEN
    // over the shell. Contact values mirror the bundled site content
    // (assets/content/group_content.json "contact"  sourced from
    // adawygroup.com/en/contact); the JSON stays the site-data source.
    GoRoute(
      path: '/privacy',
      pageBuilder: (_, state) => pushTransition(
        state,
        const PrivacyPage(
          companyName: 'Adawy Group',
          contactEmail: 'info@adawygroup.com',
          phone: '+20 100 000 2091',
        ),
      ),
    ),
  ],
  // TASK 34-S8 shape (shop/pack): unknown routes used to land on a bare
  // '404'  localized guidance with a way home now (shared AdawyNotFoundView).
  errorBuilder: (context, _) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(title: str.groupNavHome),
      body: AdawyNotFoundView(
        message: str.groupNotFound,
        actionLabel: str.groupGoHome,
        onAction: () => context.go('/home'),
      ),
    );
  },
);

/// Unknown tenant in a product deep link  same not-found view as the
/// router's errorBuilder (localized, with a way home; no lookup to hang on).
class _UnknownProductView extends StatelessWidget {
  const _UnknownProductView();

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(title: str.groupNavCompanies),
      body: AdawyNotFoundView(
        message: str.groupNotFound,
        actionLabel: str.groupGoHome,
        onAction: () => context.go('/home'),
      ),
    );
  }
}

/// Shared pushed-route transition: `pushTransition` from adawy_ui
/// (TASK ROUTER-UNIFY)  fade + upward slide, 250ms/200ms, easeOutCubic
/// (group adopted pack's values; the 50ms reverse diff is imperceptible).

class _GroupShell extends StatefulWidget {
  final StatefulNavigationShell shell;
  const _GroupShell({required this.shell});

  @override
  State<_GroupShell> createState() => _GroupShellState();
}

class _GroupShellState extends State<_GroupShell> {
  static const _chatBranchIndex = 2;

  /// AUD6-1 (2026-10-16): hoisted from build()  a fresh
  /// `sl<ChatCache>().watchUnreadCounts()` per build made StreamBuilder
  /// cancel + resubscribe the drift JOIN+GROUP BY on EVERY shell rebuild.
  /// One stream instance now lives for the shell's lifetime.
  late final Stream<Map<String, int>> _unreadCountsStream = sl<ChatCache>()
      .watchUnreadCounts();

  /// G4a scope 3: tapping the Chat tab while signed out greets the user with
  /// the auth bottom sheet. The tap is the precise trigger moment  the chat
  /// page's own listeners can't distinguish "user arrived on the tab" from
  /// "IndexedStack pre-built the branch at app start". bootstrap() is
  /// idempotent (settles instantly when already resolved), so awaiting it
  /// here closes the race where the branch was built lazily by this very tap.
  void _onDestinationSelected(BuildContext context, int i) {
    widget.shell.goBranch(i, initialLocation: i == widget.shell.currentIndex);
    if (i == _chatBranchIndex) {
      unawaited(() async {
        final cubit = sl<ChatAuthCubit>();
        await cubit.bootstrap();
        if (cubit.state.status == ChatAuthStatus.signedOut && context.mounted) {
          unawaited(showGroupAuthSheet(context));
        }
      }());
    }
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      body: widget.shell,
      // GROUP-BADGE: StreamBuilder scopes the unread rebuild to the nav bar
      // ONLY  the shell body (IndexedStack branches) never rebuilds on
      // unread changes. Signed-out state yields an empty map from the cache
      // (per-device, cleared on sign-out) so the badge is simply absent.
      bottomNavigationBar: StreamBuilder<Map<String, int>>(
        stream: _unreadCountsStream,
        initialData: const {},
        builder: (context, snapshot) {
          final total = snapshot.data?.values.fold<int>(0, (sum, n) => sum + n);
          return AdawyBottomNav(
            currentIndex: widget.shell.currentIndex,
            onTap: (i) => _onDestinationSelected(context, i),
            destinations: [
              AdawyNavDestination(
                icon: Icons.home_outlined,
                selectedIcon: Icons.home_rounded,
                label: str.groupNavHome,
              ),
              AdawyNavDestination(
                icon: Icons.apartment_outlined,
                selectedIcon: Icons.apartment_rounded,
                label: str.groupNavCompanies,
              ),
              AdawyNavDestination(
                icon: Icons.chat_bubble_outline_rounded,
                selectedIcon: Icons.chat_bubble_rounded,
                label: str.groupNavChat,
                // null when 0  AdawyNavDestination renders the badge only
                // when != null && > 0; pass null, never 0.
                badge: total != null && total > 0 ? total : null,
              ),
            ],
          );
        },
      ),
    );
  }
}
