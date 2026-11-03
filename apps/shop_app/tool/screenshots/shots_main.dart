// PILOT-ONLY screenshot entrypoint for shop_app.
// Run with:
//   flutter run -d <device> -t tool/screenshots/shots_main.dart \
//     --dart-define-from-file=.env
// Never ship this file in a release build.
import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:shop_app/injection.dart';
import 'package:shop_app/shared/locale/locale_cubit.dart';
import 'package:shop_app/shared/routing/router.dart';
import 'package:shop_app/shared/shop_identity.dart';
import 'package:shop_app/shared/theme/shop_identity_theme.dart';
import 'package:shop_app/shared/theme/theme_cubit.dart';

import 'shots.dart';

/// Armed only for the cold-entry group. Each [open] rebuilds the app tree,
/// so the next router picks up the update.
bool _armOnboarding = true;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initDI();
  runApp(ShotsRoot(builder: (_) => const _App()));
  Shots.run(script);
}

class _App extends StatefulWidget {
  const _App();

  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  late final AuthCubit _auth = sl<AuthCubit>()..restore();
  late final GoRouter _router = buildShopRouter(
    _auth,
    onboardingPending: _armOnboarding,
  );

  @override
  void initState() {
    super.initState();
    Shots.navigate = (route, args) async {
      _router.go(route, extra: args);
    };
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthCubit>.value(value: _auth),
        BlocProvider<LocaleCubit>(create: (_) => sl<LocaleCubit>()..seed()),
      ],
      child: BlocBuilder<LocaleCubit, Locale>(
        builder: (context, locale) => BlocProvider<ThemeCubit>(
          create: (_) => sl<ThemeCubit>()..seed(),
          child: BlocBuilder<ThemeCubit, ThemeMode>(
            builder: (context, themeMode) => MaterialApp.router(
              title: 'AlAdawy Shop',
              debugShowCheckedModeBanner: false,
              scaffoldMessengerKey: rootScaffoldMessengerKey,
              theme: shopIdentity
                  ? ShopTheme.build(isArabic: locale.languageCode == 'ar')
                  : AppTheme.light(),
              darkTheme: shopIdentity
                  ? ShopTheme.buildDark(isArabic: locale.languageCode == 'ar')
                  : AppTheme.dark(),
              themeMode: themeMode,
              locale: locale,
              supportedLocales: const [Locale('ar'), Locale('en')],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              routerConfig: _router,
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-screen bottom CTA center (onboarding next / finish).
Offset _bottomCta() {
  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  final size = view.physicalSize / view.devicePixelRatio;
  return Offset(size.width / 2, size.height - 52);
}

Future<void> script() async {
  // ---------------------------------------------------------------- first run
  if (want('first_run')) {
    group('01_first_run');
    await open('/onboarding', settle: 2);
    await shot('onboarding_1', desc: 'Cold entry — onboarding slide 1/3');
    await tapAt(_bottomCta());
    await wait(1);
    await shot('onboarding_2', desc: 'Cold entry — onboarding slide 2/3');
    await tapAt(_bottomCta());
    await wait(1);
    await shot('onboarding_3', desc: 'Cold entry — onboarding slide 3/3');
    await tapAt(_bottomCta());
    await wait(2);
    await shot(
      'login_after_onboarding',
      desc: 'Onboarding CTA lands the login gate',
    );
  }

  // ---------------------------------------------------------------- login
  _armOnboarding = false;
  if (want('login')) {
    group('02_login');
    await open('/login', settle: 2.5);
    // .env supplies SHOP_DEMO_* so the DEBUG page is prefilled by design.
    await shot(
      'login_default',
      desc: 'Login — demo autofill from .env (debug default)',
    );
  }

  // ---------------------------------------------------------------- auth flows
  if (want('flows')) {
    group('03_auth_flows');
    for (final route in const [
      '/sign-up',
      '/forgot-password',
      '/otp',
      '/pattern-setup',
      '/pattern-lock',
      '/biometric',
    ]) {
      await open(route, settle: 2);
      await shot(
        route.substring(1).replaceAll('-', '_'),
        desc: 'Route $route (signed out)',
      );
    }
  }

  // ---------------------------------------------------- demo gate (real submit)
  // Uses the DEBUG demo autofill from .env. Wrapped so a network hiccup can
  // never abort the run; the result screen (error or OTP layer) is the shot.
  if (want('demo')) {
    group('04_login_error');
    try {
      await open('/login', settle: 2.5);
      final tapped = await tap('دخول → إرسال OTP', after: 4);
      if (tapped) {
        await shot(
          'invalid_credentials',
          desc:
              'Login submit — inline error (real backend rejected the demo creds)',
        );
      }
    } catch (e) {
      log('demo login probe failed: $e');
    }
  }
}
