import 'package:flutter/material.dart';

/// Impeccable spacing / radius / elevation / motion tokens.
/// Single source of truth — no magic numbers in pages.
class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  static const EdgeInsets page = EdgeInsets.all(16);
  static const EdgeInsets card = EdgeInsets.all(16);
  static const EdgeInsets pageLarge = EdgeInsets.all(20);
}

/// Corner-radius tokens — radii scale with the visual weight of surfaces.
class AppRadius {
  static const double sm = 12;
  static const double md = 14;
  static const double lg = 20;
  static const double xl = 24;
  static const double pill = 999;

  static BorderRadius get smAll => BorderRadius.circular(sm);
  static BorderRadius get mdAll => BorderRadius.circular(md);
  static BorderRadius get lgAll => BorderRadius.circular(lg);
  static BorderRadius get xlAll => BorderRadius.circular(xl);
}
