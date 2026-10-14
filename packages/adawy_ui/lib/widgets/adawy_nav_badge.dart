import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

/// Unread-count nav badge pill (REUSE-W1): THE single implementation of the
/// error-pill badge language that AdawyBottomNav's `_icon` badge branch and
/// the four app-bar notification bells share. Stack + [PositionedDirectional]
/// end overhang so the badge never shifts the icon; scheme.error/onError
/// colors only (HARD RULE 2); 9px w700 `height: 1` text with the 99+ cap.
///
/// When [count] is null or <= 0 the badge renders [icon] alone (no Stack).
/// [borderRadius] keeps the mirror-posture contracts intact: the kit default
/// is the radius-7 pill; shop's bell passes its identity token's sharp
/// corner so the app-side render is unchanged.
class AdawyNavBadge extends StatelessWidget {
  /// The (unread-state) icon the badge overhangs.
  final Widget icon;

  /// Unread count; null/<= 0 renders the bare icon.
  final int? count;

  /// Pill corner. Kit default: radius 7. Shop identity: sharp (BorderRadius.zero).
  final BorderRadius borderRadius;

  const AdawyNavBadge({
    super.key,
    required this.icon,
    this.count,
    this.borderRadius = const BorderRadius.all(Radius.circular(7)),
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final count = this.count;
    if (count == null || count <= 0) return icon;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        icon,
        PositionedDirectional(
          top: -6,
          end: -8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
            constraints: const BoxConstraints(minWidth: 14, minHeight: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.error,
              borderRadius: borderRadius,
            ),
            // IMP-3: the count digit alone is invisible to screen readers;
            // the Semantics label replaces it with the localized phrase
            // (count <= 0 / null path above stays the bare icon, unchanged).
            child: Semantics(
              label: context.str.unreadCount(count),
              excludeSemantics: true,
              child: Text(
                count > 99 ? '99+' : '$count',
                style: TextStyle(
                  color: scheme.onError,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  height: 1,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
