// SHOP IDENTITY design tokens  1:1 port of the website handoff
// (aladawy-shop-flutter-handoff/flutter/lib/theme/aladawy_tokens.dart),
// itself ported 1:1 from the live WordPress theme
// (wp-content/themes/aladawy/assets/css/src/app.css). Values in logical px
// (1 CSS rem = 16 px). OKLCH colours from the CSS are converted to sRGB hex.
//
// SHOP-W4A: the public API is renamed Aladawy* -> Shop* (SHOP-OWNED code) —
// adawy_ui serves >= 2 apps and must never be rebranded; a future Aladawy*
// adoption there must not collide with this shop-local identity.
//
// Do not "eyeball" the greys lighter: ink-faint and line-control are set at
// the lightest value that still passes WCAG contrast on their surface.

import 'dart:ui' show Brightness;

import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';

/// The four identity colours (2025 guideline). Red is the only chromatic one.
abstract final class ShopBrand {
  static const Color black = Color(0xFF000000);
  static const Color charcoal = Color(0xFF1D1D1D);
  static const Color red = Color(0xFFC0272D); // never changes, on any surface
  static const Color white = Color(0xFFFFFFFF);
}

/// One surface = one full set of semantic slots. A widget reads the slots of
/// the surface it sits on, so the same widget works on paper, field or brand.
class ShopSurfaceColors {
  const ShopSurfaceColors({
    required this.ink,
    required this.inkMuted,
    required this.inkFaint,
    required this.line,
    required this.lineControl,
    required this.lineStrong,
    required this.surface,
    required this.surfaceRaised,
    required this.signal,
    required this.signalInk,
    required this.destructive,
    required this.brightness,
  });

  /// Main text and icons.
  final Color ink;

  /// Secondary text: body copy, descriptions, inactive nav.
  final Color inkMuted;

  /// Small text that must still pass AA: eyebrows, codes (SKU), hints, counts.
  final Color inkFaint;

  /// 1 px hairlines: grid lines, dividers, card borders. Decorative only.
  final Color line;

  /// Visible border of form controls (inputs, checkboxes, selects): ≥ 3:1.
  final Color lineControl;

  /// Strong rule: modal border, toast border.
  final Color lineStrong;

  /// Background.
  final Color surface;

  /// Image placeholders, hover fill, selected tier background, toasts.
  final Color surfaceRaised;

  /// Primary button, selected state, quote count badge.
  final Color signal;

  /// Text/icon on top of [signal].
  final Color signalInk;

  /// Errors.
  final Color destructive;

  final Brightness brightness;

  /// White paper, charcoal ink. Default: catalogue, product, forms.
  static const paper = ShopSurfaceColors(
    ink: Color(0xFF1D1D1D),
    inkMuted: Color(0xFF5B5B5B), // oklch(0.47 0 0)  6.8:1 on white
    inkFaint: Color(0xFF717171), // oklch(0.55 0 0)  4.9:1 on white
    line: Color(0xFFDEDEDE), // oklch(0.90 0 0)
    lineControl: Color(0xFF8C8C8C), // oklch(0.64 0 0)  3.4:1 on white
    lineStrong: Color(0xFF1D1D1D),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFF4F4F4), // oklch(0.968 0 0)
    signal: ShopBrand.red,
    signalInk: Color(0xFFFFFFFF),
    destructive: Color(0xFFAC1A1C), // oklch(0.48 0.18 27)
    brightness: Brightness.light,
  );

  /// Black field, white ink. Header, footer, stats band, "how pricing works".
  static const field = ShopSurfaceColors(
    ink: Color(0xFFFFFFFF),
    inkMuted: Color(0xFFA4A4A4), // oklch(0.72 0 0)  8.4:1 on black
    inkFaint: Color(0xFF808080), // oklch(0.60 0 0)  5.3:1 on black
    line: Color(0x24FFFFFF), // white 14 %
    lineControl: Color(0xFF696969), // oklch(0.52 0 0)
    lineStrong: Color(0x8CFFFFFF), // white 55 %
    surface: Color(0xFF000000),
    surfaceRaised: Color(0xFF1D1D1D),
    signal: ShopBrand.red,
    signalInk: Color(0xFFFFFFFF),
    destructive: Color(0xFFFF918E), // oklch(0.78 0.14 22)
    brightness: Brightness.dark,
  );

  /// Brand red, white ink. Hero, closing CTA, quote drawer header.
  /// Note the inversion: on red, the primary button is WHITE with red text.
  static const brand = ShopSurfaceColors(
    ink: Color(0xFFFFFFFF),
    inkMuted: Color(0xFFF9E9EA), // 5.0:1 on red
    inkFaint: Color(0xFFF6DFE0), // 4.6:1 on red
    line: Color(0x38FFFFFF), // white 22 %
    lineControl: Color(0x8CFFFFFF), // white 55 %
    lineStrong: Color(0xB3FFFFFF), // white 70 %
    surface: ShopBrand.red,
    surfaceRaised: Color(0xFFA21F24), // red mixed 88 % with black (oklch)
    signal: Color(0xFFFFFFFF),
    signalInk: ShopBrand.red,
    destructive: Color(0xFFFFFFFF),
    brightness: Brightness.dark,
  );
}

/// Font family names as declared in pubspec.yaml (bundled by SHOP-W1 —
/// assets/fonts/, no google_fonts at runtime for the identity theme).
abstract final class ShopFonts {
  // Latin
  static const String displayLatin =
      'Inter'; // stands in for Helvetica Now Display
  static const String bodyLatin = 'Montserrat';
  // Arabic
  static const String displayArabic = 'Tajawal'; // stands in for Graphik Arabic
  static const String bodyArabic = 'Cairo'; // stands in for GE SS Two
  // Codes, prices, quantities, eyebrows  Latin mono in BOTH languages.
  static const String mono = 'GeistMono';
}

/// Layout.
abstract final class ShopSpace {
  // Page side padding ("shell"): 20 phone, 32 from 640, 48 from 1024.
  static double gutter(double width) =>
      width >= 1024 ? 48 : (width >= 640 ? 32 : 20);
  static const double maxContentWidth = 1664; // 104rem

  // Breakpoints (Tailwind defaults used by the theme).
  static const double sm = 640;
  static const double md = 768;
  static const double lg = 1024;
  static const double xl = 1280;

  // Section vertical padding: 80 on phone, 112 from 1024.
  static double section(double width) => width >= 1024 ? 112 : 80;

  static const double headerHeight = 80; // condenses to 64 after 40 px scroll
  static const double headerHeightCondensed = 64;

  static const double hairline = 1;
}

/// Controls (heights in px).
abstract final class ShopSize {
  static const double button = 32; // .btn
  static const double buttonLg =
      36; // .btn-lg (44 on touch → use 44 in the app)
  static const double touchTarget = 44; // every tappable thing on touch screens
  static const double iconButton = 40; // .btn-icon (44 on touch)
  static const double field = 36; // .field min-height
  static const double stepper = 40; // quantity stepper, small
  static const double stepperLg = 56; // product page stepper
  static const double icon = 16; // default icon
  static const double iconHeader = 18; // header icons
  static const double countBadge = 18; // min width/height, fully round
  static const double lineThumb = 80; // quote line image
  static const double searchThumb = 40; // search result image
  static const double sheetMaxWidth = 448; // quote drawer (28rem)
  static const double sheetStartMaxWidth = 384; // menu & filters (24rem)
  static const double modalMaxWidth = 576; // search (36rem)
}

/// Sharp corners everywhere. The ONLY rounded things are full pills/circles
/// (count badges, the radio dot, the filter-count badge).
abstract final class ShopRadius {
  static const BorderRadius none = BorderRadius.zero;
  static const BorderRadius pill = BorderRadius.all(Radius.circular(9999));
}

/// Motion.
abstract final class ShopMotion {
  static const Curve easeOutQuint = Cubic(0.22, 1, 0.36, 1);
  static const Curve easeInOutQuint = Cubic(0.83, 0, 0.17, 1);

  static const Duration colour = Duration(milliseconds: 150); // hover / press
  static const Duration sheet = Duration(milliseconds: 300); // drawers slide in
  static const Duration header = Duration(milliseconds: 500); // header condense
  static const Duration imageZoom = Duration(
    milliseconds: 700,
  ); // card image 1.00 → 1.04
  static const Duration reveal = Duration(
    milliseconds: 800,
  ); // fade + rise 18 px
  static const double revealOffset = 18;
  static const Duration toastIn = Duration(milliseconds: 350);
  static const Duration toastOut = Duration(milliseconds: 200);
  static const Duration toastShort = Duration(milliseconds: 4500);
  static const Duration toastWithAction = Duration(milliseconds: 8000);
  static const Duration marqueeRun = Duration(seconds: 46);
  // REDUCED MOTION (SHOP-W4A contract): MediaQuery.disableAnimations == true
  // must render the FINAL state  reveal/imageZoom/header jump to their end
  // values and the marquee STOPS. Enforced per-widget in W4b (W4a ships
  // tokens + gate only); these constants stay motion-agnostic.
}

/// Shadows (used sparingly  the system is flat, built from 1 px lines).
abstract final class ShopShadow {
  static const List<BoxShadow> sheet = [
    BoxShadow(
      color: Color(0x40000000),
      offset: Offset(0, 10),
      blurRadius: 40,
      spreadRadius: -10,
    ),
  ];
  static const List<BoxShadow> toast = [
    BoxShadow(color: Color(0x0F000000), offset: Offset(0, 1), blurRadius: 2),
    BoxShadow(
      color: Color(0x38000000),
      offset: Offset(0, 14),
      blurRadius: 34,
      spreadRadius: -10,
    ),
  ];
  static const Color scrim = Color(0x1A000000); // + 4 px backdrop blur
}
