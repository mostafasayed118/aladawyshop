part of 'router.dart';

/// ORG-1: verbatim move of the router's support pieces from router.dart
/// (same part library  no visibility or behavior change): onboarding
/// chrome + error page + refresh stream + pure gate helpers + routes.

/// ONBOARDING-S2c: the shop's three onboarding slide icons  app-side
/// constants (icons are NOT l10n; copy comes from the l10n extension).
const _onboardingSlideIcons = [
  Icons.storefront_rounded,
  Icons.receipt_long_rounded,
  Icons.cloud_off_rounded,
];

/// ONBOARDING-QA (F4): the shop brand leads the onboarding top row  the
/// bundled mark (white on dark, red on light  the splash/login pair) via
/// [ShopBrandMark] plus the title riding l10n.
Widget _shopOnboardingLeading(BuildContext context) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const ShopBrandMark(size: 32),
      const SizedBox(width: AppSpacing.sm),
      Flexible(
        child: Text(
          context.str.shopTitle,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(letterSpacing: 2.2),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ],
  );
}

/// Auth-gated routes. Inter-layer navigation is `push` (Back works);
/// the terminal biometric layer `go`es home, clearing the auth stack.
/// Prefill + hint values flow from the injected [AuthConfig] (DEMO-ONLY).
///
/// The [StatefulShellRoute.indexedStack] below is the shop scope (NAV N3 —
/// the shop's FIRST bottom nav, via [ShopShell]): [CatalogCubit] (filter +
/// tier, single source) and [CartCubit] shared by every branch. Branches:
/// 0 = the catalog scope (/home…, paths unchanged), 1 = /cart, 2 = /invoices,
/// 3 = /account. Boot draft-restore still fires EXACTLY once from the
/// shell's [CartCubit] provider (same unawaited flow as the old ShellRoute).
///
/// TASK 34-S8: unknown routes land on [shopErrorPage]  localized guidance
/// with a way home, replacing the old bare hardcoded '404'.
Widget shopErrorPage(BuildContext context, GoRouterState state) {
  final str = context.str;
  final scheme = Theme.of(context).colorScheme;
  final tt = Theme.of(context).textTheme;
  return Scaffold(
    appBar: AdawyAppBar(
      title: str.shopTitle,
      mark: const ShopBrandMark(variant: ShopBrandMarkVariant.onDark),
    ),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 56,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            str.shopNoResults,
            style: tt.bodyLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.tonal(
            onPressed: () => context.go('/home'),
            child: Text(str.shopNavHome),
          ),
        ],
      ),
    ),
  );
}

/// Root scaffold messenger: the boot draft-restore snackbar fires from the
/// router (no page context yet)  the app-level key is the only scaffold
/// scope guaranteed to exist by the time restore resolves.
final rootScaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// AUTH-CYCLE G1: the house-standard GoRouterRefreshStream  a ChangeNotifier
/// translating the [AuthCubit] state stream into router refreshes, so every
/// auth emit re-runs the redirect. go_router 18 only REMOVES its listener on
/// dispose (information_provider.dart), never disposes the listenable  so
/// dispose() here cancels the stream subscription.
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

/// Factory function, not a global: each ShopApp owns its own GoRouter so
/// navigation state never leaks between instances (widget tests included) —
/// pack/group parity.
///
/// AUTH-CYCLE G1 (2026-10-08): the FIRST house-wide auth gate. [auth] is the
/// app-level [AuthCubit] (app.dart's BlocProvider instance)  its state
/// drives the central redirect, and its stream feeds the refreshListenable
/// so every emit re-evaluates the gate. The redirect reads STATE, never
/// storage (the 8a90898 boot-race lesson; `restoring` exists precisely so no
/// emit is lost during boot).
///
/// The decision itself lives in the pure [gateRedirect] below (unit-tested
/// in auth_gate_test.dart without pumping a single widget); the closure only
/// adapts the GoRouter signature.
String? gateRedirect(AuthState state, String location) {
  // Boot restore in flight  render wherever we are, no redirect.
  if (state.restoring) return null;
  // PUBLIC (reachable while NOT authenticated): /login + every demo-gate
  // layer + the two self-service flows. The gate's internal statuses
  // (otpRequired / patternSetup / patternRequired / biometricRequired) are
  // NOT authenticated  the layer routes MUST stay reachable through them.
  const public = {
    '/login',
    '/otp',
    '/pattern-setup',
    '/pattern-lock',
    '/biometric',
    '/forgot-password',
    '/sign-up',
  };
  // Authenticated: the auth flows are behind us  anything left open
  // (a deep link to /login, the abandoned gate stack) lands home.
  if (state.status == AuthStatus.authenticated) {
    return public.contains(location) ? '/home' : null;
  }
  // Signed out (or mid-gate): anything outside the public set → /login.
  return public.contains(location) ? null : '/login';
}

/// Q-FIX-24: pure thank-you deep-link guard  a missing/empty `id` would
/// render an empty order number + a broken WhatsApp share text, so it
/// redirects to `/home` (the receipt's unknown-id escape precedent,
/// quote_receipt_page.dart's data==null branch); a present id proceeds
/// (null = no redirect).
String? thankYouRedirect(String? id) =>
    (id == null || id.isEmpty) ? '/home' : null;

/// Q-FIX-24: the thank-you route as its own definition (the SAME shape
/// buildShopRouter mounts) so router-scoped tests can mount exactly this
/// route — never the full production shell (the router_error_test
/// precedent of reusing a production piece in a minimal router).
GoRoute get thankYouRoute => GoRoute(
  path: '/home/thank-you',
  redirect: (_, s) => thankYouRedirect(s.uri.queryParameters['id']),
  builder: (_, s) => ThankYouPage(
    quoteId: s.uri.queryParameters['id'] ?? '',
    customerName: s.uri.queryParameters['name'],
    customerPhone: s.uri.queryParameters['phone'],
  ),
);
