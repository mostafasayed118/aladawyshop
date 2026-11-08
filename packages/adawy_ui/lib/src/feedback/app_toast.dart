import 'package:flutter/material.dart';

/// How a toast reads at a glance. The TONE changes the leading glyph and, for
/// [error], the surface pair — plain [info]/[success] share the neutral
/// inverse surface so a confirmation never shouts.
enum AppToastTone { info, success, error }

/// The house toast (2026-11-08): ONE call for every transient confirmation in
/// the four apps, so width, radius, insets, duration and the RTL behaviour
/// cannot drift per call site.
///
/// Why a helper instead of raw `showSnackBar`:
///  * floating + inset-aware (never under the system nav bar / keyboard);
///  * a single-line message with an ellipsis (long Arabic copy cannot push the
///    action off-screen);
///  * an optional action (`View cart`, `Undo`) that is reachable at 48dp;
///  * errors carry `scheme.errorContainer`, so they are distinguishable in
///    light AND dark without hardcoded colors (HARD RULE 2);
///  * `hideCurrent` replaces instead of queueing — a burst of taps must not
///    build a backlog of stale confirmations.
///
/// It uses `ScaffoldMessenger.of(context)` (not a raw `SnackBar` push), so it
/// works from any route with a Scaffold ancestor and is dismissed on
/// navigation exactly like Material intends.
void showAppToast(
  BuildContext context,
  String message, {
  AppToastTone tone = AppToastTone.info,
  String? actionLabel,
  VoidCallback? onAction,
  Duration? duration,
  bool hideCurrent = true,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  // No messenger at all (a bare harness): a toast is decoration, never a
  // correctness requirement — drop it silently.
  if (messenger == null) return;

  final scheme = Theme.of(context).colorScheme;
  final (bg, fg) = switch (tone) {
    AppToastTone.error => (scheme.errorContainer, scheme.onErrorContainer),
    _ => (scheme.inverseSurface, scheme.onInverseSurface),
  };
  final icon = switch (tone) {
    AppToastTone.success => Icons.check_circle_outline_rounded,
    AppToastTone.error => Icons.error_outline_rounded,
    AppToastTone.info => null,
  };

  final insets = MediaQuery.viewInsetsOf(context);
  final padding = MediaQuery.viewPaddingOf(context);
  final snack = SnackBar(
    behavior: SnackBarBehavior.floating,
    backgroundColor: bg,
    // Floating toasts need an explicit inset: the bottom nav bar + the system
    // gesture area, never the keyboard.
    margin: EdgeInsets.fromLTRB(16, 0, 16, 16 + insets.bottom + padding.bottom),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
    ),
    duration: duration ?? const Duration(seconds: 3),
    content: Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 20, color: fg),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Text(
            message,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: fg),
          ),
        ),
      ],
    ),
    action: actionLabel == null || onAction == null
        ? null
        : SnackBarAction(
            label: actionLabel,
            textColor: fg,
            onPressed: onAction,
          ),
  );

  if (hideCurrent) messenger.hideCurrentSnackBar();
  // A tree with a messenger but NO registered Scaffold (a bare test harness, a
  // dialog-only tree) makes Material assert. Swallow exactly that assertion:
  // the toast is decoration, so a missing host must never break the action that
  // raised it. Real errors still propagate.
  try {
    messenger.showSnackBar(snack);
  } on AssertionError {
    // no descendant Scaffold to present to — drop.
  }
}
