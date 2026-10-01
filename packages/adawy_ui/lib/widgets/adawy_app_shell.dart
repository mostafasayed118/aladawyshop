import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';
import 'adawy_scaffold.dart';

/// Shared app root for the Adawy apps (TASK APP-SHELL): apps/pack_app and
/// apps/group_app carried identical ~70-line app.dart clones — DemoControls
/// state (AR/EN + theme cycle) wrapped around MaterialApp.router. This widget
/// is that clone, word for word; an app keeps only its task-switcher title
/// and its router factory. Behavior is unchanged: Arabic-first, fresh router
/// per shell instance (a global GoRouter leaks navigation state across
/// instances/widget tests), theme cycle system -> light -> dark, demo
/// controls exposed to the app bar via [DemoControlsScope].
class AdawyAppShell extends StatefulWidget {
  /// Task-switcher title only (outside Localizations) — in-app strings all
  /// flow through context.str per HARD RULE 1.
  final String title;

  /// Factory, not an instance: each app owns a fresh GoRouter per shell so
  /// navigation state never leaks between instances (widget tests included).
  final GoRouter Function() buildRouter;

  const AdawyAppShell({
    super.key,
    required this.title,
    required this.buildRouter,
  });

  @override
  State<AdawyAppShell> createState() => _AdawyAppShellState();
}

class _AdawyAppShellState extends State<AdawyAppShell> {
  late final GoRouter _router = widget.buildRouter();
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
        title: widget.title,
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
