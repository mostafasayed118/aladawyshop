import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'injection.dart';
import 'features/notifications/presentation/cubit/notifications_cubit.dart';
import 'shared/locale/locale_cubit.dart';
import 'shared/routing/router.dart';

/// CQ-08: the T13 demo-controls flag never landed (no DemoControlsScope in
/// the tree) — dead `_ar` + stale ignore deleted.
/// CATALOG-UX round 4: the real language switcher lives here — LocaleCubit
/// drives MaterialApp's `locale` (context.str follows Localizations), and the
/// choice persists per device via the shared-prefs store.
class ShopApp extends StatelessWidget {
  const ShopApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<AuthCubit>(),
      // NOTIF N-UI: the notifications cubit lives ABOVE the router — the
      // pushed /notifications center is OUTSIDE the shell subtree, so a
      // shell-level provider could not serve it; one app-run instance
      // serves both the tab bells and the center (BlocProvider closes it on
      // dispose). load() on create: cache-first, silent no-op while signed
      // out (no token → zero fetch, realtime never starts — the N-DATA
      // gate); the center's on-open load() is the post-login catch-up.
      child: BlocProvider(
        create: (_) => sl<NotificationsCubit>()..load(),
        child: BlocProvider(
          create: (_) => sl<LocaleCubit>()..seed(),
          child: BlocBuilder<LocaleCubit, Locale>(
            builder: (context, locale) => MaterialApp.router(
              title: 'AlAdawy Shop',
              debugShowCheckedModeBanner: false,
              // CATALOG-UX round 3: the boot draft-restore snackbar shows
              // through this root scope — it fires from the router before any
              // page mounts.
              scaffoldMessengerKey: rootScaffoldMessengerKey,
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              locale: locale,
              supportedLocales: const [Locale('ar'), Locale('en')],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              routerConfig: buildShopRouter(),
            ),
          ),
        ),
      ),
    );
  }
}
