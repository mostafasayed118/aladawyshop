/// Material 3 canonical window size classes, tuned to the Adawy standard
/// (approved 2026-09-29 — see ../docs/RESPONSIVE_STANDARD.md):
///
/// | Window | Width      | Typical device                        |
/// |--------|------------|---------------------------------------|
/// | mobile | < 600      | phones portrait + landscape (375/430) |
/// | tablet | 600 – 1023 | iPad portrait (810)                   |
/// | desktop| >= 1024    | iPad landscape (1080), desktop, web   |
///
/// A fourth tier, [AppBreakpoints.wide] (>= 1440), is a CONSTRAINT only —
/// it caps max content width via [AdawyContentWidth]; it never selects a
/// different layout.
enum WindowSize { mobile, tablet, desktop }

/// Single source of truth for responsive decisions. Never hardcode widths
/// in pages — resolve them through this class (or the helpers in
/// `responsive/`).
class AppBreakpoints {
  AppBreakpoints._();

  /// Exclusive upper bound of the mobile window: width < 600.
  static const double mobile = 600;

  /// Exclusive upper bound of the tablet window: 600 <= width < 1024.
  static const double tablet = 1024;

  /// Inclusive threshold of the wide tier: width >= 1440 constrains max
  /// content width only (never a different layout).
  static const double wide = 1440;

  /// Maps a pixel width to its window size class.
  static WindowSize windowOf(double width) {
    if (width < mobile) return WindowSize.mobile;
    if (width < tablet) return WindowSize.tablet;
    return WindowSize.desktop;
  }

  /// True on the wide tier (>= 1440) — use to cap content width.
  static bool isWide(double width) => width >= wide;
}
