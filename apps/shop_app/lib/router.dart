import 'package:adawy_auth/adawy_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'db/repositories.dart';
import 'injection.dart';
import 'shop/catalog_cubit.dart';
import 'shop/catalog_page.dart';
import 'shop/product_detail_page.dart';

/// Auth-gated routes. Inter-layer navigation is `push` (Back works);
/// the terminal biometric layer `go`es home, clearing the auth stack.
/// Prefill + hint values flow from the injected [AuthConfig] (DEMO-ONLY).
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
    GoRoute(
      path: '/home',
      builder: (_, _) => BlocProvider(
        create: (_) => CatalogCubit(repo: sl<ProductRepository>())..load(),
        child: const ShopCatalogPage(),
      ),
      routes: [
        GoRoute(
          path: 'product/:code',
          builder: (_, s) => ProductDetailPage(code: s.pathParameters['code']!),
        ),
      ],
    ),
  ],
  errorBuilder: (_, _) => const Scaffold(body: Center(child: Text('404'))),
);
