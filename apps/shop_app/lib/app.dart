import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'injection.dart';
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
    );
  }
}
