import 'dart:ui';

import 'package:flutter/material.dart';

import '../src/haptics/adawy_haptics.dart';

/// Glass Morph bottom navigation (NAV campaign N1).
///
/// Adopted design: a full-width translucent bar (surface alpha 0.85 over a
/// [BackdropFilter] blur, mirroring [GlassCard]'s layering) with a top
/// hairline border. The active destination morphs into a primaryContainer
/// capsule with the label BESIDE the icon inside it; inactive destinations
/// render the icon only. A destination can carry a badge count (rendered as
/// an error-colored counter over the icon's top-end, Stack+Positioned so it
/// never shifts the icon). Taps fire [AdawyHaptics.selection] first
/// (fire-and-forget — the helper already swallows platform failures), then
/// report the index through [AdawyBottomNav.onTap].
///
/// Directionality: a plain [Row] auto-mirrors in RTL — no forced LTR.
/// The bar owns its own bottom [SafeArea] (`top: false`); the parent
/// Scaffold already handles the top inset.
class AdawyNavDestination {
  /// Outlined icon (inactive state).
  final IconData icon;

  /// Filled icon (active state); falls back to [icon] when null.
  final IconData? selectedIcon;

  /// Localized label — used by the active capsule, [Semantics] and
  /// [Tooltip].
  final String label;

  /// Optional badge count. Rendered only when `!= null && > 0`.
  final int? badge;

  const AdawyNavDestination({
    required this.icon,
    this.selectedIcon,
    required this.label,
    this.badge,
  });
}

class AdawyBottomNav extends StatelessWidget {
  /// Index of the currently active destination.
  final int currentIndex;

  /// Called with the tapped destination index (after the selection haptic).
  final ValueChanged<int> onTap;

  /// Non-empty destination list.
  final List<AdawyNavDestination> destinations;

  const AdawyBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.destinations,
  }) : assert(
         destinations.length > 0,
         'AdawyBottomNav needs at least one destination',
       );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return RepaintBoundary(
      // BUGFIX (owner-reported, device screenshot): the BackdropFilter was
      // UNCLIPPED — blur bled over the WHOLE screen (GlassCard clips via
      // ClipRRect; a full-width bar has no rounded corners to clip, so the
      // cheap ClipRect bounds the filter to the bar itself).
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            decoration: BoxDecoration(
              color: scheme.surface.withValues(alpha: 0.85),
              border: Border(
                top: BorderSide(color: scheme.outlineVariant, width: 1),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    for (var i = 0; i < destinations.length; i++)
                      _destination(context, destinations[i], i),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _destination(
    BuildContext context,
    AdawyNavDestination destination,
    int index,
  ) {
    final active = index == currentIndex;
    return Expanded(
      child: Semantics(
        label: destination.label,
        button: true,
        selected: active,
        child: Tooltip(
          message: destination.label,
          child: _PressableDestination(
            active: active,
            onTap: () {
              AdawyHaptics.selection();
              onTap(index);
            },
            // Hover tint is computed inside from the hover flag so the
            // icon rebuilds with the pointer state.
            content: (hovered) => SizedBox(
              height: 48,
              child: Center(
                child: _capsule(context, destination, active, hovered),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _capsule(
    BuildContext context,
    AdawyNavDestination destination,
    bool active,
    bool hovered,
  ) {
    final scheme = Theme.of(context).colorScheme;
    // R4-MOTION (reduced motion): instant swap, no positional motion.
    final reduce = MediaQuery.of(context).disableAnimations;
    final morph = reduce ? Duration.zero : const Duration(milliseconds: 200);
    return AnimatedContainer(
      duration: morph,
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: active ? scheme.primaryContainer : null,
      ),
      child: AnimatedSwitcher(
        duration: morph,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeOutCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.9, end: 1).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            ),
            child: child,
          ),
        ),
        child: active
            ? Row(
                key: ValueKey('active-${destination.label}'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  _icon(context, destination, active, hovered),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      destination.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              )
            : _icon(context, destination, active, hovered),
      ),
    );
  }

  /// The destination icon with an optional badge overhang. The badge lives
  /// in a Stack with [Positioned] (direction-aware `end`), so its presence
  /// never shifts the icon itself. A hovered INACTIVE destination renders
  /// full-strength (desktop affordance); the idle 0.55 alpha stays otherwise.
  Widget _icon(
    BuildContext context,
    AdawyNavDestination destination,
    bool active, [
    bool hovered = false,
  ]) {
    final scheme = Theme.of(context).colorScheme;
    final icon = Icon(
      active
          ? (destination.selectedIcon ?? destination.icon)
          : destination.icon,
      color: active
          ? scheme.onPrimaryContainer
          : scheme.onSurfaceVariant.withValues(
              alpha: hovered ? 1.0 : 0.55,
            ),
      size: 22,
    );
    final count = destination.badge;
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
              borderRadius: BorderRadius.circular(7),
            ),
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
      ],
    );
  }
}

/// R4-MOTION press + hover affordance for one nav destination.
///
/// Keeps the house contract the frozen tests pin: exactly ONE opaque
/// [GestureDetector] per destination (tap area unchanged). Adds:
/// - press scale 0.96 / 140ms easeOut on tap-down (released on up/cancel);
/// - [MouseRegion] hover flag, forwarded to [content] for the inactive tint.
/// Under [MediaQuery.disableAnimations] the scale is forced to 1.0 (hover
/// tint is a color change, not motion, and stays).
class _PressableDestination extends StatefulWidget {
  final bool active;
  final VoidCallback onTap;
  final Widget Function(bool hovered) content;

  const _PressableDestination({
    required this.active,
    required this.onTap,
    required this.content,
  });

  @override
  State<_PressableDestination> createState() => _PressableDestinationState();
}

class _PressableDestinationState extends State<_PressableDestination> {
  bool _pressed = false;
  bool _hovered = false;

  void _setPressed(bool value) {
    if (_pressed != value && mounted) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap,
      child: MouseRegion(
        onEnter: (_) => mounted ? setState(() => _hovered = true) : null,
        onExit: (_) => mounted ? setState(() => _hovered = false) : null,
        child: AnimatedScale(
          scale: _pressed && !reduce ? 0.96 : 1.0,
          duration: reduce
              ? Duration.zero
              : const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          child: widget.content(_hovered),
        ),
      ),
    );
  }
}
