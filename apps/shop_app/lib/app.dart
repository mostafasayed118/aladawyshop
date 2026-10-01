import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'injection.dart';
import 'shared/routing/router.dart';

/// CQ-08: the T13 demo-controls flag never landed (no DemoControlsScope in
/// the tree) — dead `_ar` + stale ignore deleted. Locale is plain AR until
/// a real language switcher arrives; do NOT resurrect the flag for it.
class ShopApp extends StatelessWidget {
  const ShopApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<AuthCubit>(),
      child: MaterialApp.router(
        title: 'AlAdawy Shop',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        routerConfig: buildShopRouter(),
      ),
    );
  }
}
