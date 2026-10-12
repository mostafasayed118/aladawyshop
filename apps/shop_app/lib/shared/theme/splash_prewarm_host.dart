import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';

import 'package:shop_app/features/splash/presentation/splash_page.dart';
import 'package:shop_app/shared/theme/shop_identity_theme.dart';

/// SHOP-SPLASH-B: the Ink Pass splash as a PRE-WARM BOOT OVERLAY  home/login
/// builds naturally BENEATH it while it plays, and it fades away over the
/// already-live surface (no navigation anywhere; the router is back to its
/// pre-splash form). The visibility seed is a COLD-START constant: the
/// platform's default route name is read ONCE at state init and never
/// recomputed, so a cold deep link bypasses the splash entirely
/// ([splashForColdEntry]). Flag OFF never mounts this host at all.
///
/// C5 (APP-FCM wave): extracted VERBATIM from `app.dart` into this public
/// file so tests can construct it directly (the class was file-private and
/// the splash wave's boot-overlay behavior was uncoverable  "app.dart seam
/// needed"). No behavior change: the flag-ON builder wire in app.dart is
/// byte-identical, and flag OFF keeps the builder null.
class SplashPrewarmHost extends StatefulWidget {
  const SplashPrewarmHost({super.key, required this.child});

  final Widget child;

  @override
  State<SplashPrewarmHost> createState() => _SplashPrewarmHostState();
}

class _SplashPrewarmHostState extends State<SplashPrewarmHost> {
  // Cold-start constant: the initializer runs ONCE on first read (state
  // init) and is never recomputed  only flipped off by the completion
  // callback below.
  late bool _splashVisible = splashForColdEntry(
    PlatformDispatcher.instance.defaultRouteName,
  );

  @override
  Widget build(BuildContext context) {
    // SHOP-D1 (structural fix #2): the host surface is brightness-aware —
    // dark resolves the Field surface so the slot Text stays legible
    // (a const paper wrap under a dark ThemeData paints white ink on
    // white). The splash overlay itself stays charcoal: dark-native,
    // correct in both modes. The builder context sits BELOW MaterialApp,
    // so the resolved theme is available here.
    final stack = Stack(
      children: [
        widget.child,
        if (_splashVisible)
          SplashOverlay(
            onCompleted: () => setState(() => _splashVisible = false),
          ),
      ],
    );
    return Theme.of(context).brightness == Brightness.dark
        ? ShopSurface.field(child: stack)
        : ShopSurface.paper(child: stack);
  }
}
