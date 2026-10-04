import 'dart:async';

import 'package:flutter/services.dart';

/// R3 haptics seam: ONE vocabulary for the shop's confirmation taps.
/// Fire-and-forget — the platform-channel future is never awaited (the
/// round-9 unmocked-channel lesson: awaiting it in a FakeAsync test stalls).
/// Local to shop_app for now; promote to adawy_ui when a second app adopts
/// it (governance §4.1 — a package must serve >= 2 apps).
abstract final class AdawyHaptics {
  /// An item landed in the quote cart (card [+], detail CTA, scan hit).
  static void addToCart() => unawaited(HapticFeedback.mediumImpact());

  /// A quote submit succeeded end-to-end (local write + handoff).
  static void submitSuccess() => unawaited(HapticFeedback.heavyImpact());
}
