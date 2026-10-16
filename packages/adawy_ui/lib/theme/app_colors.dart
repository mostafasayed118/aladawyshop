import 'package:flutter/material.dart';

/// Adawy Group minimal palette  matched to adawygroup.com:
/// charcoal ink + warm off-white + muted bronze, sage as quiet functional.
class AppColors {
  static const ink = Color(0xFF1C1F24);
  static const inkSoft = Color(0xFF262B32);
  static const inkWarm = Color(0xFF33302A);
  static const paper = Color(0xFFFAF8F2);
  static const cardLight = Colors.white;
  static const bronze = Color(0xFF97805A);
  static const bronzeDeep = Color(0xFF6B5738);
  static const bronzeLight = Color(0xFFC9AC7D);
  static const sage = Color(0xFF5F6E63);
  static const danger = Color(0xFFB0442F);
  static const success = Color(0xFF4F7A5A);
  // Was 0xFF8A8578 (3.68:1 on white, 3.46:1 on paper  below the WCAG AA 4.5
  // it needs as the hint/label TEXT colour app_theme sets on it). Darkened to
  // the lightest value that passes both (4.95 / 4.66), measured 2026-10-16.
  static const muted = Color(0xFF76705D);

  static const darkBg = Color(0xFF121417);
  static const darkCard = Color(0xFF1A1D22);
  static const darkBorder = Color(0x26FFFFFF);
}
