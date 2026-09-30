import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Monorepo-wide skeleton gate (TASK 1 — shimmer is banned, this is the only
/// loading-shimmer entry point).
///
/// Prod passes real content with [enabled] true while loading; widget tests
/// pass [enabled] false so no shimmer ticker runs under test (and never
/// `pumpAndSettle` a screen wrapped in this).
class AdawySkeleton extends StatelessWidget {
  final bool enabled;
  final Widget child;
  const AdawySkeleton({super.key, this.enabled = true, required this.child});

  @override
  Widget build(BuildContext context) {
    return Skeletonizer(enabled: enabled, child: child);
  }
}
