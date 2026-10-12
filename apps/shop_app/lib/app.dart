import 'dart:async';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import 'injection.dart';
import 'features/notifications/data/fcm_message_service.dart';
import 'features/notifications/data/fcm_registration_service.dart';
import 'features/notifications/presentation/cubit/notifications_cubit.dart';
import 'shared/auth/shop_auth_uid.dart';
import 'shared/locale/locale_cubit.dart';
import 'shared/routing/router.dart';
import 'shared/shop_identity.dart';
import 'shared/theme/shop_identity_theme.dart';
import 'shared/theme/splash_prewarm_host.dart';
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

/// 2C-3 session-triggered start  the SAME gate as startFcmRegistration:
/// resolves the FCM message service ONLY behind a real Supabase session;
/// false (demo gate / signed out) and a THROWN storage read (flutter tests
/// have no platform channels) both return before the service is ever
/// resolved, so no firebase channel is touched there. Signed out = the
/// service never starts  a tray tap still opens the app, but no navigation
/// event fires.
Future<void> startFcmMessages() async {
  try {
    if (!await sl<ShopAuthUid>().hasSupabaseSession()) return;
  } catch (_) {
    return; // storage unavailable = signed-out posture (tests / desktop)
  }
  try {
    await sl<FcmMessageService>().start();
  } catch (_) {
    // start() catches internally; this belt-and-braces keeps a tap-handling
    // hiccup from ever crashing the boot path.
  }
}

/// 2C-3 sign-out trigger  drops the tap subscriptions (restart-safe); on a
/// never-started service this is a no-op (stop() checks `_active` first).
Future<void> stopFcmMessages() async {
  try {
    await sl<FcmMessageService>().stop();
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
    // 2C-3: the router instance is captured so the tap listener can push
    // without a go_router context (see _FcmTapListener  the InheritedGoRouter
    // sits INSIDE the delegate, below this whole tree).
    // HOTFIX (2C-3 follow-up): this build context sits ABOVE the
    // BlocProvider<AuthCubit> created below, so a bare context.read throws
    // ProviderNotFoundException on cold device boot (no test mounts ShopApp,
    // which is why the suite stayed green). Prefer an ancestor instance when
    // one exists (harness/test embedding); otherwise fall back to the locator
    // singleton, which is the identical object the inner provider serves
    // (its create returns sl<AuthCubit>() itself).
    AuthCubit routerCubit;
    try {
      routerCubit = context.read<AuthCubit>();
    } on Exception {
      routerCubit = sl<AuthCubit>();
    }
    final router = buildShopRouter(
      routerCubit,
      onboardingPending: onboardingPending,
    );
    return _FcmTapListener(
      router: router,
      child: BlocProvider(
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
              unawaited(startFcmMessages());
              unawaited(_syncSentryUser());
              // NOTIF N-FIX-1: the badge is deaf until the center opens once —
              // the boot create ran load() pre-login (signed-out no-op). The
              // authenticated emit re-runs load() on the SAME lazy instance
              // (idempotent; the realtime start gate dedupes the feed).
              unawaited(sl<NotificationsCubit>().load());
            } else if (state.status == AuthStatus.initial) {
              unawaited(stopFcmRegistration());
              unawaited(stopFcmMessages());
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
              // 2C-3 boot start rides the same ONE-time create: arms tap
              // handling when a session already exists (warm restart).
              unawaited(startFcmMessages());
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
                          ? ShopTheme.build(
                              isArabic: locale.languageCode == 'ar',
                            )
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
                      // byte-identical. C5: the host lives in its own public
                      // file (shared/theme/splash_prewarm_host.dart) so tests
                      // construct it; the wire is unchanged.
                      builder: shopIdentity
                          ? (context, child) => SplashPrewarmHost(child: child!)
                          : null,
                      locale: locale,
                      supportedLocales: const [Locale('ar'), Locale('en')],
                      localizationsDelegates: const [
                        GlobalMaterialLocalizations.delegate,
                        GlobalWidgetsLocalizations.delegate,
                        GlobalCupertinoLocalizations.delegate,
                      ],
                      routerConfig: router,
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

/// 2C-3: the app-side tap consumer  subscribes [FcmMessageService.taps] for
/// the app's lifetime and pushes `/notifications` on EVERY tap (the
/// destination is always the center  Option 1). A minimal StatefulWidget so
/// the subscription has a real dispose.
///
/// It pushes on the ROUTER INSTANCE, not `context.push`: go_router 18.0.2
/// places InheritedGoRouter INSIDE the delegate (its `builderWithNav` wraps
/// the Navigator), so every context ABOVE the Router  this whole app.dart
/// tree  resolves "No GoRouter found". The instance call is the identical
/// public push.
class _FcmTapListener extends StatefulWidget {
  const _FcmTapListener({required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  @override
  State<_FcmTapListener> createState() => _FcmTapListenerState();
}

class _FcmTapListenerState extends State<_FcmTapListener> {
  StreamSubscription<void>? _sub;

  @override
  void initState() {
    super.initState();
    // Constructing the lazySingleton here touches no Firebase channel: the
    // step-seam defaults are tear-offs, invoked only inside start().
    _sub = sl<FcmMessageService>().taps.listen(_onTap);
  }

  void _onTap(void event) {
    // A signed-out cold tap composes this push and the central auth gate
    // rewrites it to /login (gateRedirect)  accepted fail-soft, no
    // pending-tap persistence.
    unawaited(widget.router.push('/notifications'));
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
