import 'dart:async';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/injection.dart';
import 'package:shop_app/shared/data/catalog_category_store.dart';
import 'package:shop_app/shared/data/catalog_sort_store.dart';
import 'package:shop_app/shared/data/catalog_tier_store.dart';
import 'package:shop_app/shared/data/onboarding_version_store.dart';
import 'package:shop_app/shared/routing/shop_shell.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/account/presentation/pages/account_page.dart';
import 'package:shop_app/features/account/presentation/pages/forgot_password_page.dart';
import 'package:shop_app/features/account/presentation/pages/sign_up_page.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/catalog/presentation/pages/about_page.dart';
import 'package:shop_app/features/catalog/presentation/pages/catalog_page.dart';
import 'package:shop_app/features/catalog/presentation/pages/home_page.dart';
import 'package:shop_app/features/catalog/presentation/pages/product_detail_page.dart';
import 'package:shop_app/features/catalog/presentation/pages/scan_page.dart';
import 'package:shop_app/features/quote/presentation/pages/cart_page.dart';
import 'package:shop_app/features/quote/presentation/pages/checkout_page.dart';
import 'package:shop_app/features/quote/presentation/pages/quote_page.dart';
import 'package:shop_app/features/quote/presentation/pages/quote_receipt_page.dart';
import 'package:shop_app/features/quote/presentation/pages/quotes_history_page.dart';
import 'package:shop_app/features/quote/presentation/pages/thank_you_page.dart';
import 'package:shop_app/features/account/presentation/cubit/passkeys_cubit.dart';
import 'package:shop_app/features/account/presentation/pages/passkeys_page.dart';
import 'package:shop_app/features/notifications/presentation/pages/notifications_page.dart';
import 'package:shop_app/features/sync/presentation/widgets/sync_bootstrap.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/shared/shop_identity.dart';
import 'package:shop_app/shared/widgets/shop_brand_mark.dart';

part 'router_support.dart';

/// SHOP-F3 route gate — canonical const in shared/shop_identity.dart
/// (leaf import: no app↔router cycle, drags nothing).

GoRouter buildShopRouter(AuthCubit auth, {bool onboardingPending = false}) {
  // ONBOARDING-S2c: cold-entry arm  main() resolves the boot decision
  // (splash's cold-entry predicate + stored version) BEFORE the router
  // exists, so this stays a plain bool the redirect reads (the 8a90898
  // lesson: the gate reads state, never storage). The route's onDone
  // disarms: skip/CTA wrote the seen-version and go('/login') re-enters
  // gateRedirect  signed out stays at /login, an authenticated restore
  // lands /home (the same destination the entry logic picks).
  var onboardingArmed = onboardingPending;
  return GoRouter(
    initialLocation: '/login',
    refreshListenable: GoRouterRefreshStream(auth.stream),
    redirect: (context, state) {
      // ONBOARDING-S2c: while armed, the cold entry is held at /onboarding —
      // BEFORE gateRedirect (which would bounce the unauthenticated route to
      // /login). Deep links boot with pending=false and never see this
      // branch (byte-identical deep-link behavior).
      if (onboardingArmed) {
        return state.matchedLocation == '/onboarding' ? null : '/onboarding';
      }
      return gateRedirect(auth.state, state.matchedLocation);
    },
    routes: [
      // ONBOARDING-S2c: top-level (no shell)  skip/CTA hand back through
      // onDone; the page itself navigates nowhere.
      GoRoute(
        path: '/onboarding',
        builder: (ctx, _) => AdawyOnboardingPage(
          // ONBOARDING-QA (F4): the top row speaks as the SHOP (mark +
          // title), not the shared group logo; content injection only.
          leading: _shopOnboardingLeading(ctx),
          slides: [
            for (final (i, slide) in ShopStrings(
              ctx.str,
            ).onboardingSlides.indexed)
              AdawyOnboardingSlide(
                title: slide.$1,
                body: slide.$2,
                icon: _onboardingSlideIcons[i],
              ),
          ],
          onDone: () {
            onboardingArmed = false;
            unawaited(
              const SharedPrefsOnboardingVersionStore().write(
                kOnboardingVersion,
              ),
            );
            ctx.go('/login');
          },
        ),
      ),
      GoRoute(
        path: '/login',
        builder: (ctx, _) {
          final auth = sl<AuthConfig>();
          return LoginPage(
            initialEmail: auth.demoEmail,
            initialPassword: auth.demoPassword,
            onOtpRequired: () => ctx.push('/otp'),
            // REVIEW-FIX (F1): passkey success lands a FULL session with no
            // intermediate layer  go home exactly like BiometricPage.
            onAuthenticated: () => ctx.go('/home'),
            // AUTH-CYCLE Task C: the self-service links (secondary screens →
            // push, HARD RULES §3).
            onForgotPassword: () => ctx.push('/forgot-password'),
            onSignUp: () => ctx.push('/sign-up'),
            // SHOP-BRAND: the login gate speaks as the shop  store name +
            // bundled mark (white on dark, red on light; the splash pair).
            brandTitle: ctx.str.shopTitle,
            brandMarkDark: 'assets/brand/logo-mark-white.png',
            brandMarkLight: 'assets/brand/logo-mark-red.png',
          );
        },
      ),
      GoRoute(
        path: '/otp',
        builder: (ctx, _) => OtpPage(
          demoCode: sl<AuthConfig>().demoOtp,
          onPatternSetup: () => ctx.push('/pattern-setup'),
          onPatternRequired: () => ctx.push('/pattern-lock'),
        ),
      ),
      GoRoute(
        path: '/pattern-setup',
        builder: (ctx, _) =>
            PatternSetupPage(onBiometricRequired: () => ctx.push('/biometric')),
      ),
      GoRoute(
        path: '/pattern-lock',
        builder: (ctx, _) =>
            PatternLockPage(onBiometricRequired: () => ctx.push('/biometric')),
      ),
      GoRoute(
        path: '/biometric',
        builder: (ctx, _) =>
            BiometricPage(onAuthenticated: () => ctx.go('/home')),
      ),
      // AUTH-CYCLE G3: forgot password  email → 6-digit code → new password,
      // ONE page (local step state, no pushed sub-routes). Success re-reads
      // the persisted session through AuthCubit.restore() and the gate above
      // redirects home.
      GoRoute(
        path: '/forgot-password',
        builder: (_, _) => const ForgotPasswordPage(),
      ),
      // AUTH-CYCLE G4: self sign-up  session lands immediately (auto-confirm
      // project) or the page swaps to the check-inbox state.
      GoRoute(path: '/sign-up', builder: (_, _) => const SignUpPage()),
      // NOTIF N-UI: the notification center  a TOP-LEVEL pushed route
      // (full-screen: the bottom nav stays behind) reading the app-level
      // NotificationsCubit provided above the router (app.dart).
      GoRoute(
        path: '/notifications',
        builder: (_, _) => const NotificationsPage(),
      ),
      // ACCOUNT-FULL: passkey management  a TOP-LEVEL pushed route
      // (full-screen like /notifications; the shop router carries no
      // _pushTransition helper). The PasskeysCubit is PAGE-SCOPED (house
      // §4.9): created per push, loading once on entry, closed with the page.
      GoRoute(
        path: '/account/passkeys',
        builder: (_, _) => BlocProvider(
          create: (_) => PasskeysCubit(repo: sl<AuthRepository>())..load(),
          child: const PasskeysPage(),
        ),
      ),
      // PRIVACY-2: the shared privacy policy  TOP-LEVEL pushed full-screen
      // (the /notifications precedent; no pushTransition in this router).
      GoRoute(
        path: '/privacy',
        builder: (_, _) => const PrivacyPage(
          companyName: 'AlAdawy Shop',
          contactEmail: 'info@aladawyshop.com',
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (_) {
                final cart = sl<CartCubit>();
                // S-15 G1: boot restore  draft lines return from the device-local
                // table resolved against the CURRENT shelf (fresh prices, unknown
                // codes pruned silently). Fire-and-forget: the shell paints with
                // an empty cart and the restored lines land on the next frame.
                // CATALOG-UX round 3: a non-zero restore confirms with one
                // snackbar via the ROOT messenger (no page context exists yet);
                // 0 stays silent (first launch / pruned-only drafts).
                // NAV N3: the indexedStack shell is built once and kept alive,
                // so this still fires EXACTLY once per app run.
                unawaited(
                  cart.restore().then((restored) {
                    if (restored <= 0) return;
                    final ctx = rootScaffoldMessengerKey.currentContext;
                    if (ctx == null || !ctx.mounted) return;
                    rootScaffoldMessengerKey.currentState!.showSnackBar(
                      SnackBar(
                        content: Text(ctx.str.draftRestored(restored)),
                        // CATALOG-UX round 4: the user can discard the restored
                        // draft right from the snackbar (clear wipes state +
                        // the persisted table).
                        action: SnackBarAction(
                          label: ctx.str.draftClear,
                          onPressed: cart.clear,
                        ),
                      ),
                    );
                  }),
                );
                return cart;
              },
            ),
            BlocProvider(
              create: (_) => CatalogCubit(
                repo: sl<ProductRepository>(),
                // CATALOG-UX round 2: the sort choice persists per device.
                sortStore: const SharedPrefsCatalogSortStore(),
                // CATALOG-UX round 4: so does the wholesale tier.
                tierStore: const SharedPrefsCatalogTierStore(),
                // CATALOG-UX round 8: so does the category filter.
                categoryStore: const SharedPrefsCatalogCategoryStore(),
              )..load(),
            ),
            BlocProvider(create: (_) => sl<SyncCubit>()),
          ],
          child: SyncBootstrap(child: ShopShell(shell: shell)),
        ),
        branches: [
          // Branch 0  the catalog scope: the old shell's routes VERBATIM
          // (paths unchanged for deep links).
          // SHOP-F3: flag ON → /home is the identity MARKETING home and the
          // catalog moves to /home/catalog. Flag OFF (default) → today's map
          // VERBATIM: the compile-time const eliminates the other branch
          // entirely, so the flag-off route list is byte-identical. The store
          // tab needs no edit in either state  a StatefulShellBranch's
          // initialLocation is its FIRST route (/home), which is exactly the
          // marketing home when the flag is on.
          StatefulShellBranch(
            routes: [
              if (shopIdentity) ...[
                GoRoute(path: '/home', builder: (_, _) => const ShopHomePage()),
                GoRoute(
                  path: '/home/catalog',
                  builder: (_, _) => const ShopCatalogPage(),
                ),
              ] else
                GoRoute(
                  path: '/home',
                  builder: (_, _) => const ShopCatalogPage(),
                ),
              GoRoute(
                path: '/home/quote',
                builder: (_, _) => const QuotePage(),
              ),
              // SHOP-F1: the identity-native checkout  the page is launched
              // by the quote-page CTA ONLY when the SHOP_IDENTITY flag is ON
              // (the route itself is inert otherwise; nothing links to it).
              GoRoute(
                path: '/home/checkout',
                builder: (_, _) => const CheckoutPage(),
              ),
              // SHOP-F2: the identity-native thank-you + about pages  same
              // inert-route pattern: nothing links to them when the flag is
              // OFF (thank-you's only navigator is the checkout success
              // block; about's only entry is the account hub, flag ON).
              // Args ride the query string (URI-encoded; the receipt uses a
              // path param, but thank-you carries three optional values).
              // Q-FIX-24: the shared definition above adds the empty-id
              // redirect guard.
              thankYouRoute,
              GoRoute(
                path: '/home/about',
                builder: (_, _) => const AboutPage(),
              ),
              // CATALOG-UX round 4: barcode scan is a SELF-CONTAINED
              // SESSION  codes land in the cart inside the scan page
              // itself; the push adopts nothing back into the catalog
              // search (catalog_page.dart _scanCode).
              GoRoute(path: '/home/scan', builder: (_, _) => const ScanPage()),
              GoRoute(
                path: '/home/product/:code',
                builder: (_, s) =>
                    ProductDetailPage(code: s.pathParameters['code']!),
              ),
              // TASK SHOP-RECEIPT: local quote history + per-quote receipt. Both
              // read ONLY the locally persisted rows (audit option B)  no server
              // surface. The receipt is the submit-snackbar action target.
              GoRoute(
                path: '/home/quotes',
                builder: (_, _) => const QuotesHistoryPage(),
              ),
              GoRoute(
                path: '/home/quotes/:id',
                builder: (_, s) =>
                    QuoteReceiptPage(quoteId: s.pathParameters['id']!),
              ),
            ],
          ),
          // Branch 1  the cart tab: minimal bag page; the send flow itself
          // stays at /home/quote (CartPage's CTA pushes it).
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/cart', builder: (_, _) => const CartPage()),
            ],
          ),
          // Branch 2  the invoices tab: the SAME history page as /home/quotes
          // (rows push the receipt at /home/quotes/:id in branch 0).
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/invoices',
                builder: (_, _) => const QuotesHistoryPage(),
              ),
            ],
          ),
          // Branch 3  the account tab: minimal identity / login CTA.
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/account', builder: (_, _) => const AccountPage()),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: shopErrorPage,
  );
}
