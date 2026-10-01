import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import 'shared/routing/build_group_router.dart';

/// Adawy Group portfolio app — company app 3 of 10 (tenant company_id='group').
/// 3-tab shell (home / companies / chat); the AI chat backend arrives in a
/// later task. Arabic-first with the shared AppTheme; the app bar carries the
/// AR/EN + theme demo controls (DemoControlsScope), same as pack_app.
class GroupApp extends StatefulWidget {
  const GroupApp({super.key});
  @override
  State<GroupApp> createState() => _GroupAppState();
}

class _GroupAppState extends State<GroupApp> {
  // Fresh router per app instance — see buildGroupRouter's doc.
  late final GoRouter _router = buildGroupRouter();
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
        // all flow through context.str per HARD RULE 1 (pack_app precedent).
        title: 'Adawy Group',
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
