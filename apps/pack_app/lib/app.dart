import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import 'shared/routing/router.dart';

/// Aladawy Pack app — B2B catalog + quote builder (no accounts, no payment,
/// mirrors aladawypack.com). Arabic-first with the shared AppTheme; the
/// app bar carries the AR/EN + theme demo controls (DemoControlsScope).
class PackApp extends StatefulWidget {
  const PackApp({super.key});
  @override
  State<PackApp> createState() => _PackAppState();
}

class _PackAppState extends State<PackApp> {
  // Fresh router per app instance — see buildPackRouter's doc.
  late final GoRouter _router = buildPackRouter();
  bool _ar = true;
  bool _system = true;
  ThemeMode _mode = ThemeMode.system;

  void _cycleTheme() {
    setState(() {
      if (_system) {
        _system = false;
        _mode = ThemeMode.light;
      } else if (_mode == ThemeMode.light) {
        _mode = ThemeMode.dark;
      } else {
        _system = true;
        _mode = ThemeMode.system;
      }
    });
  }

  void _toggleLang() => setState(() => _ar = !_ar);

  @override
  Widget build(BuildContext context) {
    return DemoControlsScope(
      ar: _ar,
      system: _system,
      onCycleTheme: _cycleTheme,
      onToggleLang: _toggleLang,
      child: MaterialApp.router(
        // Task-switcher title only (outside Localizations) — in-app strings
        // all flow through context.str per HARD RULE 1 (shop_app precedent).
        title: 'Aladawy Pack',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: _mode,
        locale: Locale(_ar ? 'ar' : 'en'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        routerConfig: _router,
      ),
    );
  }
}
