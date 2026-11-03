// ThemeData + the surface system for the shop identity  1:1 port of the
// website handoff (aladawy-shop-flutter-handoff/flutter/lib/theme/
// aladawy_theme.dart), renamed Aladawy* -> Shop* (SHOP-OWNED, SHOP-W4A).
//
//   MaterialApp(
//     locale: const Locale('ar'),           // Arabic is the default language
//     theme: ShopTheme.build(isArabic: true),
//     builder: (context, child) => ShopSurface.paper(child: child!),
//   )
//
// Wrap a section in ShopSurface.field(...) or ShopSurface.brand(...)
// and everything inside reads that surface's colours via
// ShopSurface.of(context).

import 'package:flutter/material.dart';

import 'shop_identity_tokens.dart';

/// Puts a surface (paper / field / brand) around [child]: paints its
/// background, sets the default text colour, and exposes its slots.
class ShopSurface extends InheritedWidget {
  const ShopSurface._({required this.colors, required super.child, super.key});

  final ShopSurfaceColors colors;

  static Widget paper({Key? key, required Widget child}) =>
      _wrap(key, ShopSurfaceColors.paper, child);
  static Widget field({Key? key, required Widget child}) =>
      _wrap(key, ShopSurfaceColors.field, child);
  static Widget brand({Key? key, required Widget child}) =>
      _wrap(key, ShopSurfaceColors.brand, child);

  static Widget _wrap(Key? key, ShopSurfaceColors c, Widget child) =>
      ShopSurface._(
        key: key,
        colors: c,
        child: ColoredBox(
          color: c.surface,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: c.ink),
            child: IconTheme.merge(
              data: IconThemeData(color: c.ink, size: ShopSize.icon),
              child: child,
            ),
          ),
        ),
      );

  /// Slots of the nearest surface; paper when there is none.
  static ShopSurfaceColors of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShopSurface>()?.colors ??
      ShopSurfaceColors.paper;

  @override
  bool updateShouldNotify(ShopSurface oldWidget) => oldWidget.colors != colors;
}

abstract final class ShopTheme {
  /// The LIGHT identity  white paper. The handoff's default theme.
  static ThemeData build({required bool isArabic}) => _identity(
    ShopSurfaceColors.paper,
    isArabic: isArabic,
    bottomSheetBackground: ShopBrand.white,
  );

  /// SHOP-D1: the DARK identity  the handoff's own documented Field
  /// column (shop_identity_tokens.dart `ShopSurfaceColors.field`, the
  /// header/footer/stats band surface) mapped into the SAME ThemeData
  /// slots as [build], value-by-value. Nothing invented: every slot reads
  /// a Field token; the square world, the red signal and the by-design
  /// black app bar are identical in both modes.
  static ThemeData buildDark({required bool isArabic}) => _identity(
    ShopSurfaceColors.field,
    isArabic: isArabic,
    // D1 FIX (needs-fix #1): the sheet stops hardwiring white  it
    // reads the Field raised slot like every other raised container.
    bottomSheetBackground: ShopSurfaceColors.field.surfaceRaised,
  );

  static ThemeData _identity(
    ShopSurfaceColors c, {
    required bool isArabic,
    required Color bottomSheetBackground,
  }) {
    final body = isArabic ? ShopFonts.bodyArabic : ShopFonts.bodyLatin;
    final display = isArabic ? ShopFonts.displayArabic : ShopFonts.displayLatin;
    const square = RoundedRectangleBorder(borderRadius: BorderRadius.zero);
    final buttonText = TextStyle(
      fontFamily: body,
      fontSize: 14,
      fontWeight: FontWeight.w500,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: body,
      scaffoldBackgroundColor: c.surface,
      splashFactory:
          NoSplash.splashFactory, // the web has no ripples: colour shifts only
      highlightColor: Colors.transparent,
      colorScheme: ColorScheme(
        brightness: c.brightness,
        primary: c.signal,
        onPrimary: c.signalInk,
        secondary: ShopBrand.charcoal,
        onSecondary: ShopBrand.white,
        error: c.destructive,
        onError: ShopBrand.white,
        surface: c.surface,
        onSurface: c.ink,
        onSurfaceVariant: c.inkMuted,
        surfaceContainerHighest: c.surfaceRaised,
        outline: c.lineControl,
        outlineVariant: c.line,
      ),
      dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
      textTheme: TextTheme(
        displayLarge: TextStyle(
          fontFamily: display,
          fontWeight: FontWeight.w800,
          color: c.ink,
        ),
        headlineLarge: TextStyle(
          fontFamily: display,
          fontWeight: FontWeight.w800,
          color: c.ink,
        ),
        titleLarge: TextStyle(
          fontFamily: display,
          fontWeight: FontWeight.w700,
          color: c.ink,
        ),
        bodyLarge: TextStyle(
          fontFamily: body,
          fontSize: 16,
          height: 1.625,
          color: c.ink,
        ),
        bodyMedium: TextStyle(
          fontFamily: body,
          fontSize: 14,
          height: 1.625,
          color: c.ink,
        ),
        bodySmall: TextStyle(
          fontFamily: body,
          fontSize: 12,
          height: 1.5,
          color: c.inkMuted,
        ),
        labelLarge: buttonText,
      ),
      // Primary: red block, white label. 44 px tall on touch.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.signal,
          foregroundColor: c.signalInk,
          disabledBackgroundColor: c.signal.withAlpha(128),
          minimumSize: const Size(0, ShopSize.touchTarget),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: square,
          textStyle: buttonText,
          elevation: 0,
        ),
      ),
      // Outline: 1 px hairline border, surface fill, ink label.
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.ink,
          backgroundColor: c.surface,
          side: BorderSide(color: c.line),
          minimumSize: const Size(0, ShopSize.touchTarget),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: square,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.ink,
          shape: square,
          textStyle: buttonText,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: c.inkMuted,
          minimumSize: const Size.square(ShopSize.touchTarget),
          shape: square,
        ),
      ),
      // Fields: transparent, 1 px line-control border (3:1), red-ish border on error.
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: false,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        hintStyle: TextStyle(color: c.inkFaint, fontSize: 14),
        labelStyle: TextStyle(
          color: c.ink,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        errorStyle: TextStyle(color: c.destructive, fontSize: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: c.lineControl),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: c.lineControl),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: c.ink, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: c.destructive),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: c.destructive, width: 2),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: square,
        side: BorderSide(color: c.lineControl),
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.signal : c.surface,
        ),
        checkColor: WidgetStatePropertyAll(c.signalInk),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.signal : c.lineControl,
        ),
      ),
      chipTheme: ChipThemeData(
        shape: square,
        side: BorderSide(color: c.line),
        backgroundColor: c.surface,
        labelStyle: TextStyle(
          fontFamily: body,
          fontSize: 12,
          color: c.inkMuted,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        shape: square,
        backgroundColor: bottomSheetBackground,
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
          side: BorderSide(color: c.lineStrong),
        ),
        backgroundColor: c.surface,
      ),
      drawerTheme: const DrawerThemeData(
        shape: square,
        backgroundColor: ShopBrand.black,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.surfaceRaised,
        contentTextStyle: TextStyle(
          fontFamily: body,
          fontSize: 14,
          height: 1.5,
          color: c.ink,
        ),
        actionTextColor: c.ink,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
          side: BorderSide(color: c.lineStrong),
        ),
        elevation: 0,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.signal),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xD9000000), // black 85 % over blurred content
        foregroundColor: ShopBrand.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: ShopSpace.headerHeight,
      ),
    );
  }
}
