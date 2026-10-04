import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Thin haptics helper (TASK UI-KIT-R3): the kit's only door into
/// [HapticFeedback], so the apps never call the service directly (or forget
/// the platform guards).
///
/// - [selection] — [HapticFeedback.selectionClick]: discrete taps on
///   selectable kit elements (delivery-slot tiles, section actions).
/// - [light] — [HapticFeedback.lightImpact]: confirmatory taps (coupon
///   apply, retry, CTA buttons).
/// - [success] — [HapticFeedback.mediumImpact]: success confirmations —
///   caller-driven; the kit renders outcomes it is handed, so the apps fire
///   this at their own success moments.
///
/// Web-safe: every call is a no-op on [kIsWeb]. The platform call is also
/// swallowed when no implementation answers (widget tests / plugin-less
/// environments) — haptics must never crash a UI path.
class AdawyHaptics {
  const AdawyHaptics._();

  /// Discrete selection tap.
  static void selection() => _guard(HapticFeedback.selectionClick);

  /// Confirmatory tap.
  static void light() => _guard(HapticFeedback.lightImpact);

  /// Success confirmation.
  static void success() => _guard(HapticFeedback.mediumImpact);

  static void _guard(Future<void> Function() impact) {
    if (kIsWeb) return;
    impact().catchError((Object _) {});
  }
}
