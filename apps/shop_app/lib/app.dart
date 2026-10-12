import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'injection.dart';
import 'features/notifications/data/fcm_registration_service.dart';
import 'features/notifications/presentation/cubit/notifications_cubit.dart';
import 'features/splash/presentation/splash_page.dart';
import 'shared/auth/shop_auth_uid.dart';
import 'shared/locale/locale_cubit.dart';
import 'shared/routing/router.dart';
import 'shared/shop_identity.dart';
import 'shared/theme/shop_identity_theme.dart';
import 'shared/theme/theme_cubit.dart';

/// SHOP-W4A identity gate  canonical const lives in shared/shop_identity.dart
/// (S-FIX-6: ONE definition). The W4A comment used to claim "compile-time
/// const, default false" while the code said `defaultValue: true`  stale
/// from W4A; the flag is ON by default since W4b flipped the app. Re-exported
/// so the historic `app.dart` symbol keeps resolving for any importer.
export 'shared/shop_identity.dart' show shopIdentity;

/// 2C-2 session-triggered start  resolves the FCM service ONLY behind a
/// real Supabase session: false (demo gate / signed out) and a THROWN
/// storage read (flutter tests have no platform channels) both return
/// before `sl<FcmRegistrationService>()` is ever resolved  the service is
/// never constructed, so no firebase channel is touched there.
Future<void> startFcmRegistration() async {
  try {
    if (!await sl<ShopAuthUid>().hasSupabaseSession()) return;
  } catch (_) {
    return; // storage unavailable = signed-out posture (tests / desktop)
  }
  try {
    await sl<FcmRegistrationService>().start();
  } catch (_) {
    // start() catches internally; this belt-and-braces keeps a registration
    // hiccup from ever crashing the boot path.
  }
}

/// 2C-2 sign-out trigger  best-effort unregister; on a never-started
/// service this is a no-op (stop() checks `_active` before anything).
Future<void> stopFcmRegistration() async {
  try {
    await sl<FcmRegistrationService>().stop();
  } catch (_) {
    // Teardown must never crash the app either.
  }
}

/// SENTRY-S2a: user context = {id: auth uid, data: {company_id}}  ZERO PII
/// beyond the opaque ids (never email/phone/name). Set on every
/// `authenticated` emit (gate success / passkey / boot restore), cleared on
/// the signed-out one. Observability side-channel  must never break the
/// auth flow (same belt-and-braces as startFcmRegistration above); the uid
/// decodes offline from the session JWT (ShopAuthUid), never the network.
Future<void> _syncSentryUser() async {
  try {
    setAdawySentryUser(
      userId: await sl<ShopAuthUid>().uid(),
      companyId: sl<CompanyConfig>().companyId,
    );
  } catch (_) {
    // sl/session hiccups (harnesses bypassing initDI) stay a silent no-op.
  }
}

/// CQ-08: the T13 demo-controls flag never landed (no DemoControlsScope in
/// the tree)  dead `_ar` + stale ignore deleted.
/// CATALOG-UX round 4: the real language switcher lives here  LocaleCubit
/// drives MaterialApp's `locale` (context.str follows Localizations), and the
/// choice persists per device via the shared-prefs store.
class ShopApp extends StatelessWidget {
  const ShopApp({super.key, this.onboardingPending = false});

  /// ONBOARDING-S2c: the boot decision made in main() BEFORE the router
  /// exists (splash's cold-entry predicate + stored seen-version)  default
  /// false keeps every direct construction (widget tests included)
  /// byte-identical.
  final bool onboardingPending;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      // AUTH-CYCLE G1: boot session restore  fire-and-forget (the cubit is
      // emitted-to, never awaited; the router gate consumes the result in the
      // next task). ONE call site; group/pack/print get restore later.
      // AUTH-CYCLE Task C: the create ALSO points the interceptor's
      // session-dead callback at THIS cubit  a dead refresh session cleared
      // storage already, so restore() re-reads the empty store and emits the
      // final signed-out state; the G1 redirect lands /login and the FCM
      // listener below stops on the `initial` emit.
      create: (_) {
        final cubit = sl<AuthCubit>()..restore();
        sl<SessionDeadHub>().onSessionDead = () => unawaited(cubit.restore());
        return cubit;
      },
      // 2C-2: session acquire → (re)register the device token; sign-out
      // (the ONLY transition back to `initial`) → unregister. Boot itself
      // is handled once inside the notifications provider's create below.
      child: BlocListener<AuthCubit, AuthState>(
        listener: (context, state) {
          if (state.status == AuthStatus.authenticated) {
            unawaited(startFcmRegistration());
            unawaited(_syncSentryUser());
            // NOTIF N-FIX-1: the badge is deaf until the center opens once —
            // the boot create ran load() pre-login (signed-out no-op). The
            // authenticated emit re-runs load() on the SAME lazy instance
            // (idempotent; the realtime start gate dedupes the feed).
            unawaited(sl<NotificationsCubit>().load());
          } else if (state.status == AuthStatus.initial) {
            unawaited(stopFcmRegistration());
            clearAdawySentryUser();
          }
        },
        // NOTIF N-UI: the notifications cubit lives ABOVE the router  the
        // pushed /notifications center is OUTSIDE the shell subtree, so a
        // shell-level provider could not serve it; one app-run instance
        // serves both the tab bells and the center (BlocProvider closes it on
        // dispose). load() on create: cache-first, silent no-op while signed
        // out (no token → zero fetch, realtime never starts  the N-DATA
        // gate); the center's on-open load() is the post-login catch-up.
        // 2C-2 boot start rides this same create: ONE time at boot —
        // registers when a session already exists (warm restart); a
        // signed-out/demo boot (and every widget test) resolves nothing.
        child: BlocProvider(
          create: (_) {
            unawaited(startFcmRegistration());
            return sl<NotificationsCubit>()..load();
          },
          child: BlocProvider(
            create: (_) => sl<LocaleCubit>()..seed(),
            child: BlocBuilder<LocaleCubit, Locale>(
              builder: (context, locale) => BlocProvider(
                // SHOP-D1: the tri-state theme mode (system/light/dark,
                // persisted)  provided next to the LocaleCubit; the only
                // writer is the identity account hub's switcher, so the
                // flag-OFF build stays on the implicit system mode
                // (byte-identical).
                create: (_) => sl<ThemeCubit>()..seed(),
                child: BlocBuilder<ThemeCubit, ThemeMode>(
                  builder: (context, themeMode) => MaterialApp.router(
                    title: 'AlAdawy Shop',
                    // N-AUD-3: the OS task-switcher/window title follows the
                    // live locale  onGenerateTitle wins over the fallback
                    // `title` (kept byte-identical; shopTitle's EN pair IS
                    // the old hardcoded string). The callback's context sits
                    // below Localizations, so context.str is legal here.
                    onGenerateTitle: (context) => context.str.shopTitle,
                    debugShowCheckedModeBanner: false,
                    // CATALOG-UX round 3: the boot draft-restore snackbar
                    // shows through this root scope  it fires from the
                    // router before any page mounts.
                    scaffoldMessengerKey: rootScaffoldMessengerKey,
                    // SHOP-W4A: flag ON → the website identity theme
                    // (shop-owned ShopTheme.build, isArabic follows the
                    // live locale) wrapped in ShopSurface.paper  exactly
                    // the handoff's usage comment. Flag OFF (default) →
                    // today's AppTheme, byte-identical.
                    theme: shopIdentity
                        ? ShopTheme.build(isArabic: locale.languageCode == 'ar')
                        : AppTheme.light(),
                    // SHOP-D1: flag ON → the identity's dark face is
                    // ShopTheme.buildDark (the handoff's own Field column);
                    // it activates ONLY when the mode resolves dark  the
                    // light render is today's, byte-identical. Flag OFF
                    // keeps today's AppTheme.dark().
                    darkTheme: shopIdentity
                        ? ShopTheme.buildDark(
                            isArabic: locale.languageCode == 'ar',
                          )
                        : AppTheme.dark(),
                    themeMode: themeMode,
                    // SHOP-SPLASH-B: flag ON → the identity surface hosts
                    // the pre-warm boot overlay (the splash plays ABOVE the
                    // booting app; no route, no navigation). Flag OFF
                    // (default) → the builder stays null  today's boot,
                    // byte-identical.
                    builder: shopIdentity
                        ? (context, child) => _SplashPrewarmHost(child: child!)
                        : null,
                    locale: locale,
                    supportedLocales: const [Locale('ar'), Locale('en')],
                    localizationsDelegates: const [
                      GlobalMaterialLocalizations.delegate,
                      GlobalWidgetsLocalizations.delegate,
                      GlobalCupertinoLocalizations.delegate,
                    ],
                    routerConfig: buildShopRouter(
                      context.read<AuthCubit>(),
                      onboardingPending: onboardingPending,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// SHOP-SPLASH-B: the Ink Pass splash as a PRE-WARM BOOT OVERLAY  home/login
/// builds naturally BENEATH it while it plays, and it fades away over the
/// already-live surface (no navigation anywhere; the router is back to its
/// pre-splash form). The visibility seed is a COLD-START constant: the
/// platform's default route name is read ONCE at state init and never
/// recomputed, so a cold deep link bypasses the splash entirely
/// ([splashForColdEntry]). Flag OFF never mounts this host at all.
class _SplashPrewarmHost extends StatefulWidget {
  const _SplashPrewarmHost({required this.child});

  final Widget child;

  @override
  State<_SplashPrewarmHost> createState() => _SplashPrewarmHostState();
}

class _SplashPrewarmHostState extends State<_SplashPrewarmHost> {
  // Cold-start constant: the initializer runs ONCE on first read (state
  // init) and is never recomputed  only flipped off by the completion
  // callback below.
  late bool _splashVisible = splashForColdEntry(
    PlatformDispatcher.instance.defaultRouteName,
  );

  @override
  Widget build(BuildContext context) {
    // SHOP-D1 (structural fix #2): the host surface is brightness-aware —
    // dark resolves the Field surface so the slot Text stays legible
    // (a const paper wrap under a dark ThemeData paints white ink on
    // white). The splash overlay itself stays charcoal: dark-native,
    // correct in both modes. The builder context sits BELOW MaterialApp,
    // so the resolved theme is available here.
    final stack = Stack(
      children: [
        widget.child,
        if (_splashVisible)
          SplashOverlay(
            onCompleted: () => setState(() => _splashVisible = false),
          ),
      ],
    );
    return Theme.of(context).brightness == Brightness.dark
        ? ShopSurface.field(child: stack)
        : ShopSurface.paper(child: stack);
  }
}
