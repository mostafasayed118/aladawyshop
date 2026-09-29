import 'package:adawy_auth/adawy_auth.dart';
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
import 'package:shop_app/features/sync/services/sync_bootstrap.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';

/// Auth-gated routes. Inter-layer navigation is `push` (Back works);
/// the terminal biometric layer `go`es home, clearing the auth stack.
/// Prefill + hint values flow from the injected [AuthConfig] (DEMO-ONLY).
///
/// The [ShellRoute] below is the shop scope: [CatalogCubit] (filter + tier,
/// single source) and [CartCubit] shared by catalog, detail and quote pages.
final shopRouter = GoRouter(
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
      builder: (ctx, _) => PatternSetupPage(
        onBiometricRequired: () => ctx.push('/biometric'),
      ),
    ),
    GoRoute(
      path: '/pattern-lock',
      builder: (ctx, _) => PatternLockPage(
        onBiometricRequired: () => ctx.push('/biometric'),
      ),
    ),
    GoRoute(
      path: '/biometric',
      builder: (ctx, _) => BiometricPage(
        onAuthenticated: () => ctx.go('/home'),
      ),
    ),
    ShellRoute(
      builder: (_, _, child) => MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => sl<CartCubit>()),
          BlocProvider(create: (_) => CatalogCubit(repo: sl<ProductRepository>())..load()),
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
      ],
    ),
  ],
  errorBuilder: (_, _) => const Scaffold(body: Center(child: Text('404'))),
);
