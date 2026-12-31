import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand colours.
  static const Color ink = Color(0xFF17324D);
  static const Color inkDark = Color(0xFF10283D);
  static const Color teal = Color(0xFF0F766E);

  // Compatibility names for older files that used app_colors.dart.
  static const Color primary = ink;
  static const Color secondary = teal;

  // Surfaces and borders.
  static const Color background = Color(0xFFF4F7FA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceAlt = Color(0xFFEEF3F7);
  static const Color secondaryContainer = Color(0xFFDCEFEB);
  static const Color outline = Color(0xFFD8E1E9);
  static const Color outlineStrong = Color(0xFFB8C6D3);

  // Text.
  static const Color textPrimary = Color(0xFF1B2935);
  static const Color textSecondary = Color(0xFF5D6D7C);
  static const Color textMuted = Color(0xFF82909C);

  // Semantic states (also used by attendance screens).
  static const Color success = Color(0xFF247A50);
  static const Color warning = Color(0xFFB76A12);
  static const Color danger = Color(0xFFB3261E);
  static const Color info = Color(0xFF24649A);
  static const Color excused = Color(0xFF546E7A);

  // Legacy attendance colour names.
  static const Color present = success;
  static const Color absent = danger;
  static const Color late = warning;
}
