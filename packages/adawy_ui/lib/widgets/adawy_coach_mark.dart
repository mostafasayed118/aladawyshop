import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_tokens.dart';

/// Persistence contract for coach marks — "don't show again" state.
/// Faked in widget tests; the production implementation is
/// [SharedPreferencesCoachMarkStore].
abstract class CoachMarkStore {
  /// Whether the user already dismissed [markId] permanently.
  Future<bool> isDismissed(String markId);

  /// Persists the permanent dismissal of [markId].
  Future<void> dismiss(String markId);
}

/// SharedPreferences-backed [CoachMarkStore]. Keys are namespaced per mark
/// id — ids carry the app prefix (`shop.categorySwitcher`,
/// `pack.builderIntro`), so multiple apps sharing one prefs file never
/// collide: `adawy_coach_mark.<markId>` → `true`.
class SharedPreferencesCoachMarkStore implements CoachMarkStore {
  const SharedPreferencesCoachMarkStore();

  static const _prefix = 'adawy_coach_mark.';

  /// The persisted key for [markId].
  String keyFor(String markId) => '$_prefix$markId';

  @override
  Future<bool> isDismissed(String markId) async =>
      (await SharedPreferences.getInstance()).getBool(keyFor(markId)) ??
      false;

  @override
  Future<void> dismiss(String markId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(keyFor(markId), true);
  }
}

/// One-shot onboarding hint anchored to a feature row (TASK T1).
///
/// Renders [message] in a bubble attached directly above [child] with a
/// downward arrow pointing at it. Two ways out: the ✕ hides the bubble for
/// the current build only; "Don't show again" persists through
/// [CoachMarkStore] so the next app build never shows the mark again.
///
/// Strings: [message] is caller-owned localized copy (HARD RULE 1 — each
/// app names its own mark + string); the bubble chrome resolves itself via
/// `context.str`. Colors: colorScheme surfaces only (HARD RULE 2) —
/// `inverseSurface`/`onInverseSurface` flip correctly in Light and Dark.
///
/// Store failures are fail-closed: an unavailable store hides the mark
/// (never blocks the UI, keeps plugin-less test environments deterministic).
class AdawyCoachMark extends StatefulWidget {
  const AdawyCoachMark({
    super.key,
    required this.markId,
    required this.message,
    required this.child,
    this.store,
  }) : assert(markId != '', 'markId must name the mark (app.feature)');

  /// Namespaced id, `<app>.<feature>` (e.g. `shop.categorySwitcher`) —
  /// becomes the store key, so apps/marks never collide.
  final String markId;

  /// Localized hint copy (caller-owned via `context.str`).
  final String message;

  /// The anchored feature row the bubble points at.
  final Widget child;

  /// Persistence override for tests; defaults to the
  /// [SharedPreferencesCoachMarkStore].
  final CoachMarkStore? store;

  @override
  State<AdawyCoachMark> createState() => _AdawyCoachMarkState();
}

class _AdawyCoachMarkState extends State<AdawyCoachMark> {
  bool _bubbleVisible = false;

  CoachMarkStore get _store =>
      widget.store ?? const SharedPreferencesCoachMarkStore();

  @override
  void initState() {
    super.initState();
    _restoreVisibility();
  }

  @override
  void didUpdateWidget(covariant AdawyCoachMark oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.markId != widget.markId) _restoreVisibility();
  }

  Future<void> _restoreVisibility() async {
    bool dismissed;
    try {
      dismissed = await _store.isDismissed(widget.markId);
    } catch (_) {
      // Fail-closed: a broken store must never block the UI (also keeps
      // plugin-less test environments deterministic — the mark stays hidden).
      dismissed = true;
    }
    if (!mounted) return;
    setState(() => _bubbleVisible = !dismissed);
  }

  /// ✕ — hide this build only; the store is untouched.
  void _dismissForNow() => setState(() => _bubbleVisible = false);

  /// "Don't show again" — hide AND persist.
  Future<void> _dismissForever() async {
    setState(() => _bubbleVisible = false);
    try {
      await _store.dismiss(widget.markId);
    } catch (_) {
      // Non-fatal: the bubble is already gone; worst case the mark re-shows
      // next build, which beats crashing over a broken store.
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final str = context.str;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_bubbleVisible) ...[
          Material(
            color: scheme.inverseSurface,
            borderRadius: AppRadius.mdAll,
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.lg,
                top: AppSpacing.xs,
                bottom: AppSpacing.xs,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tt.bodyMedium?.copyWith(
                        color: scheme.onInverseSurface,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _dismissForever,
                    style: TextButton.styleFrom(
                      foregroundColor: scheme.onInverseSurface,
                    ),
                    child: Text(str.coachDontShowAgain),
                  ),
                  IconButton(
                    tooltip: str.coachDismiss,
                    onPressed: _dismissForNow,
                    color: scheme.onInverseSurface,
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            ),
          ),
          Center(
            child: CustomPaint(
              size: const Size(14, 7),
              painter: _DownTrianglePainter(color: scheme.inverseSurface),
            ),
          ),
        ],
        widget.child,
      ],
    );
  }
}

/// The bubble's pointer — a small triangle pointing down at the anchor.
class _DownTrianglePainter extends CustomPainter {
  _DownTrianglePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_DownTrianglePainter oldDelegate) =>
      oldDelegate.color != color;
}
