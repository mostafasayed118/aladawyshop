import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:adawy_l10n/l10n_x.dart';
import '../theme/app_colors.dart';
import 'adawy_logo.dart';

/// Demo-level controls (theme cycle + language) owned by [_AdawyAppState]-level
/// state in app.dart — [AdawyAppBar] reads them so the buttons live in the
/// app bar on every screen instead of a floating overlay.
class DemoControlsScope extends InheritedWidget {
  final bool ar;
  final bool system;
  final VoidCallback onCycleTheme;
  final VoidCallback onToggleLang;
  const DemoControlsScope({
    super.key,
    required this.ar,
    required this.system,
    required this.onCycleTheme,
    required this.onToggleLang,
    required super.child,
  });

  static DemoControlsScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DemoControlsScope>();

  @override
  bool updateShouldNotify(DemoControlsScope old) =>
      ar != old.ar || system != old.system;
}

/// Shared app bar with Adawy mark + automatic back button + bronze hairline.
/// Shows back whenever the route can pop (pushed detail screens),
/// hides it on tab roots & auth entry screens.
class AdawyAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;
  final bool showBack;

  /// Caller-owned leading mark (e.g. an app-bundled brand PNG). Null keeps
  /// the drawn AdawyLogo tile — every existing call site unchanged.
  final Widget? mark;
  const AdawyAppBar({
    super.key,
    required this.title,
    this.actions,
    this.showBack = true,
    this.mark,
  });

  @override
  Size get preferredSize => const Size.fromHeight(66);

  @override
  Widget build(BuildContext context) {
    final canPop = showBack && context.canPop();
    final demo = DemoControlsScope.maybeOf(context);
    final str = context.str;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AppBar(
      automaticallyImplyLeading: false,
      leading: canPop
          ? IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              // Back in RTL must point the other way (Material spec):
              // flip the glyph visually — IconData unchanged so tests and
              // semantics stay pinned.
              icon: Transform.flip(
                flipX: Directionality.of(context) == TextDirection.rtl,
                child: const Icon(Icons.arrow_back_rounded),
              ),
              onPressed: () => context.pop(),
            )
          : null,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          mark ?? const AdawyLogo(size: 30),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).appBarTheme.titleTextStyle,
            ),
          ),
        ],
      ),
      actions: [
        ...?actions,
        if (demo != null)
          IconButton(
            tooltip:
                '${str.themeLabel}: ${demo.system ? str.themeSystem : (dark ? str.themeDark : str.themeLight)}',
            icon: Icon(
              demo.system
                  ? Icons.brightness_auto_rounded
                  : dark
                  ? Icons.dark_mode_rounded
                  : Icons.light_mode_rounded,
            ),
            onPressed: demo.onCycleTheme,
          ),
        if (demo != null)
          IconButton(
            tooltip: str.languageLabel,
            icon: Text(
              demo.ar ? 'EN' : 'عر',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
            ),
            onPressed: demo.onToggleLang,
          ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(2),
        child: Container(
          height: 2,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.transparent,
                AppColors.bronzeLight,
                Colors.transparent,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
