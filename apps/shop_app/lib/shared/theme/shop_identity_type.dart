// Shop identity type scale  1:1 port of the website handoff
// (aladawy-shop-flutter-handoff/flutter/lib/theme/aladawy_type.dart),
// renamed Aladawy* -> Shop* (SHOP-OWNED, SHOP-W4A). The whole family pair
// swaps with the language:
//   English: Inter (display) + Montserrat (body)
//   Arabic:  Tajawal (display) + Cairo (body)
// Codes, prices and quantities are always Geist Mono with Latin digits.
//
// The three display sizes are fluid on the web (CSS clamp against the
// viewport width); [ShopType] reproduces that from the screen width.

import 'package:flutter/painting.dart';

import 'shop_identity_tokens.dart';

class ShopType {
  ShopType({required this.isArabic, required this.screenWidth});

  final bool isArabic;
  final double screenWidth;

  String get _display =>
      isArabic ? ShopFonts.displayArabic : ShopFonts.displayLatin;
  String get _body => isArabic ? ShopFonts.bodyArabic : ShopFonts.bodyLatin;

  /// CSS clamp(min, base + vw%, max) in px.
  double _fluid(double min, double base, double vw, double max) =>
      (base + screenWidth * vw / 100).clamp(min, max);

  /// Arabic never gets letter-spacing (it breaks the joins).
  double _track(double em, double size) => isArabic ? 0 : em * size;

  static const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

  // ── Display scale ──────────────────────────────────────────────────────
  // Hero headline, 404 "Not here."  44 px on a phone, up to 136 px.
  TextStyle get display {
    final size = _fluid(44, 19.2, 7.2, 136);
    return TextStyle(
      fontFamily: _display,
      fontSize: size,
      fontWeight: FontWeight.w800,
      height: isArabic ? 1.32 : 0.92,
      letterSpacing: _track(-0.03, size),
    );
  }

  // Section headings, page titles  32 px on a phone, up to 68 px.
  TextStyle get headline {
    final size = _fluid(32, 16, 3.6, 68);
    return TextStyle(
      fontFamily: _display,
      fontSize: size,
      fontWeight: FontWeight.w800,
      height: isArabic ? 1.35 : 1.0,
      letterSpacing: _track(-0.025, size),
    );
  }

  // Product name on the product page, category names, sub-headings  22 → 34 px.
  TextStyle get title {
    final size = _fluid(22, 16, 1.3, 34);
    return TextStyle(
      fontFamily: _display,
      fontSize: size,
      fontWeight: FontWeight.w700,
      height: isArabic ? 1.45 : 1.1,
      letterSpacing: _track(-0.015, size),
    );
  }

  /// Small mono caps label above headings ("CATALOGUE  53", "PRICE").
  /// Falls back to Cairo for Arabic text.
  TextStyle get eyebrow => TextStyle(
    fontFamily: ShopFonts.mono,
    fontFamilyFallback: const [ShopFonts.bodyArabic],
    fontSize: 11,
    fontWeight: FontWeight.w600,
    height: 1,
    letterSpacing: _track(0.18, 11),
  ); // render the text .toUpperCase() for Latin

  // ── Body ───────────────────────────────────────────────────────────────
  TextStyle get bodyLg => TextStyle(
    fontFamily: _body,
    fontSize: 18,
    height: 1.625,
  ); // hero lead on tablets
  TextStyle get body => TextStyle(
    fontFamily: _body,
    fontSize: 16,
    height: 1.625,
  ); // lead paragraphs
  TextStyle get bodySm => TextStyle(
    fontFamily: _body,
    fontSize: 14,
    height: 1.625,
  ); // descriptions, nav, buttons
  TextStyle get caption => TextStyle(
    fontFamily: _body,
    fontSize: 13,
    height: 1.625,
  ); // tier descriptions, specs
  TextStyle get small => TextStyle(
    fontFamily: _body,
    fontSize: 12,
    height: 1.5,
  ); // hints, legal, errors
  TextStyle get micro => TextStyle(
    fontFamily: _body,
    fontSize: 11,
    height: 1.5,
  ); // "EGP / pack" after a price

  TextStyle get cardName => TextStyle(
    fontFamily: _body,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.375,
  );
  TextStyle get stepTitle => TextStyle(
    fontFamily: _body,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 1.5,
  );
  TextStyle get label => TextStyle(
    fontFamily: _body,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 1.43,
  );
  TextStyle get button => TextStyle(
    fontFamily: _body,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 1.43,
  );
  TextStyle get menuItem => TextStyle(
    fontFamily: _display,
    fontSize: 30,
    fontWeight: FontWeight.w700,
    height: isArabic ? 1.45 : 1.2,
  );
  TextStyle get stat => TextStyle(
    fontFamily: _display,
    fontSize: screenWidth >= 1024 ? 60 : 48,
    fontWeight: FontWeight.w700,
    height: 1,
    fontFeatures: _tabular,
  );

  // ── Mono (codes, money, quantities)  always tabular figures ───────────
  //
  // DIGITS DECISION (SHOP-W4A  recorded here, NOT wired): the website
  // contract (§3.1) mandates LATIN digits ALWAYS  prices/codes/quantities
  // render "59" even under the AR locale. The current display layer
  // (UI-KIT-R1) localizes to Arabic-Indic (٥٩) in AR instead. Identity GO
  // implies LATIN WINS. W4b MUST route every money/qty display through
  // W2's `formatMoney` (the pure function) so the digit policy lives in ONE
  // place  W4a is foundation-only: no widget is edited here, and these
  // styles are consumed by W4b widgets (tabular figures pinned per the
  // handoff on every mono style below).
  TextStyle get code => const TextStyle(
    fontFamily: ShopFonts.mono,
    fontSize: 11,
    height: 1.5,
    fontFeatures: _tabular,
  ); // "59" on a card
  TextStyle get priceCard => const TextStyle(
    fontFamily: ShopFonts.mono,
    fontSize: 15,
    fontWeight: FontWeight.w500,
    fontFeatures: _tabular,
  );
  TextStyle get priceProduct => const TextStyle(
    fontFamily: ShopFonts.mono,
    fontSize: 20,
    fontWeight: FontWeight.w500,
    fontFeatures: _tabular,
  );
  TextStyle get totalLarge => const TextStyle(
    fontFamily: ShopFonts.mono,
    fontSize: 30,
    fontWeight: FontWeight.w500,
    fontFeatures: _tabular,
  ); // product page total
  TextStyle get totalDrawer => const TextStyle(
    fontFamily: ShopFonts.mono,
    fontSize: 20,
    fontWeight: FontWeight.w500,
    fontFeatures: _tabular,
  );
  TextStyle get lineTotal => const TextStyle(
    fontFamily: ShopFonts.mono,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    fontFeatures: _tabular,
  );
  TextStyle get qty => const TextStyle(
    fontFamily: ShopFonts.mono,
    fontSize: 14,
    fontFeatures: _tabular,
  );
  TextStyle get qtyLg => const TextStyle(
    fontFamily: ShopFonts.mono,
    fontSize: 18,
    fontWeight: FontWeight.w500,
    fontFeatures: _tabular,
  );

  /// Tag / chip on product images ("BESTSELLER", "NEW", "WHOLESALE").
  TextStyle get tag => TextStyle(
    fontFamily: ShopFonts.mono,
    fontFamilyFallback: const [ShopFonts.bodyArabic],
    fontSize: 10,
    height: 1.5,
    letterSpacing: _track(0.05, 10),
  );
}
