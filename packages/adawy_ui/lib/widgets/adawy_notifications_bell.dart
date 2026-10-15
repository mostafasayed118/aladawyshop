import 'package:flutter/material.dart';

import 'adawy_nav_badge.dart';

/// App-bar notifications bell (KIT-P1 W2): THE single implementation of the
/// IconButton + unread-badge shape the four apps' notification bells shared.
/// BLOC-FREE by contract (adawy_ui never depends on flutter_bloc — the
/// [AdawyCatalogPageShell] precedent): the caller keeps its BlocBuilder and
/// feeds the current [unreadCount], its localized [tooltip] and the route
/// [onTap].
///
/// Unread state: filled icon overhung by the shared [AdawyNavBadge] error
/// pill; with [liveRegion] (default true) the badge rides a liveRegion
/// semantics node so screen readers announce every unread tick (shop
/// N-FIX-16 parity). Pass false to keep a pre-kit semantics tree
/// byte-identical. Read state: outline icon, no badge, no wrapper node.
///
/// Touch target: plain [IconButton] (48x48 house minimum).
class AdawyNotificationsBell extends StatelessWidget {
  /// Current unread count from the caller's notifications state; <= 0
  /// renders the bare outline icon.
  final int unreadCount;

  /// Localized tooltip (caller-owned string).
  final String tooltip;

  /// Tap action — conventionally `context.push('/notifications')`.
  final VoidCallback onTap;

  /// Badge pill corner. Null = the [AdawyNavBadge] kit default (radius 7);
  /// shop's identity passes its sharp-corner token.
  final BorderRadius? badgeBorderRadius;

  /// Whether the unread badge announces ticks as a live region.
  final bool liveRegion;

  const AdawyNotificationsBell({
    super.key,
    required this.unreadCount,
    required this.tooltip,
    required this.onTap,
    this.badgeBorderRadius,
    this.liveRegion = true,
  });

  @override
  Widget build(BuildContext context) {
    Widget? icon;
    if (unreadCount > 0) {
      final badge = AdawyNavBadge(
        icon: const Icon(Icons.notifications_rounded),
        count: unreadCount,
        borderRadius:
            badgeBorderRadius ?? const BorderRadius.all(Radius.circular(7)),
      );
      // liveRegion=false must not add ANY node the pre-kit bells lacked,
      // so the wrapper is skipped entirely rather than built with false.
      icon = liveRegion ? Semantics(liveRegion: true, child: badge) : badge;
    }
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: icon ?? const Icon(Icons.notifications_none_rounded),
    );
  }
}
