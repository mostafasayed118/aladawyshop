import 'dart:async';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/injection.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/catalog/presentation/pages/catalog_page.dart';
import 'package:shop_app/features/catalog/presentation/pages/product_detail_page.dart';
import 'package:shop_app/features/quote/presentation/pages/quote_page.dart';
import 'package:shop_app/features/quote/presentation/pages/quote_receipt_page.dart';
import 'package:shop_app/features/quote/presentation/pages/quotes_history_page.dart';
import 'package:shop_app/features/sync/services/sync_bootstrap.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';

/// Auth-gated routes. Inter-layer navigation is `push` (Back works);
/// the terminal biometric layer `go`es home, clearing the auth stack.
/// Prefill + hint values flow from the injected [AuthConfig] (DEMO-ONLY).
///
/// The [ShellRoute] below is the shop scope: [CatalogCubit] (filter + tier,
/// single source) and [CartCubit] shared by catalog, detail and quote pages.
///
/// TASK 34-S8: unknown routes land on [shopErrorPage] — localized guidance
/// with a way home, replacing the old bare hardcoded '404'.
Widget shopErrorPage(BuildContext context, GoRouterState state) {
  final str = context.str;
  final scheme = Theme.of(context).colorScheme;
  final tt = Theme.of(context).textTheme;
  return Scaffold(
    appBar: AdawyAppBar(title: str.shopTitle),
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
            str.shopNotFound,
            style: tt.bodyLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.tonal(
            onPressed: () => context.go('/home'),
            child: Text(str.shopGoHome),
          ),
        ],
      ),
    ),
  );
}

/// Factory function, not a global: each ShopApp owns its own GoRouter so
/// navigation state never leaks between instances (widget tests included) —
/// pack/group parity.
GoRouter buildShopRouter() => GoRouter(
  initialLocation: '/login',
  routes: [
    GoRoute(
      path: '/login',
      builder: (ctx, _) {
        final auth = sl<AuthConfig>();
        return LoginPage(
          initialEmail: auth.demoEmail,
          initialPassword: auth.demoPassword,
          onOtpRequired: () => ctx.push('/otp'),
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
    ShellRoute(
      builder: (_, _, child) => MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) {
              final cart = sl<CartCubit>();
              // S-15 G1: boot restore — draft lines return from the device-local
              // table resolved against the CURRENT shelf (fresh prices, unknown
              // codes pruned silently). Fire-and-forget: the shell paints with
              // an empty cart and the restored lines land on the next frame.
              unawaited(cart.restore());
              return cart;
            },
          ),
          BlocProvider(
            create: (_) => CatalogCubit(repo: sl<ProductRepository>())..load(),
          ),
          BlocProvider(create: (_) => sl<SyncCubit>()),
        ],
        child: SyncBootstrap(child: child),
      ),
      routes: [
        GoRoute(path: '/home', builder: (_, _) => const ShopCatalogPage()),
        GoRoute(path: '/home/quote', builder: (_, _) => const QuotePage()),
        GoRoute(
          path: '/home/product/:code',
          builder: (_, s) => ProductDetailPage(code: s.pathParameters['code']!),
        ),
        // TASK SHOP-RECEIPT: local quote history + per-quote receipt. Both
        // read ONLY the locally persisted rows (audit option B) — no server
        // surface. The receipt is the submit-snackbar action target.
        GoRoute(
          path: '/home/quotes',
          builder: (_, _) => const QuotesHistoryPage(),
        ),
        GoRoute(
          path: '/home/quotes/:id',
          builder: (_, s) => QuoteReceiptPage(quoteId: s.pathParameters['id']!),
        ),
      ],
    ),
  ],
  errorBuilder: shopErrorPage,
);
