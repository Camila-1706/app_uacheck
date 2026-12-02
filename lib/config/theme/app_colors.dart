import 'package:flutter/material.dart';

class AppColors {
  static bool isDark = false;

  static const brandGreen = Color(0xFF145A3A);
  static const primaryDark = Color(0xFF0D3B27);
  static const primaryOnDark = Color(0xFF3FA66E);

  static const lightBackground = Color(0xFFF5F8F6);
  static const darkBackground = Color(0xFF0F1613);
  static const darkSurface = Color(0xFF18221C);

  static const textMuted = Color(0xFF6B7A72);

  static const danger = Color(0xFFD64545);
  static const warning = Color(0xFFD98A12);
  static const info = Color(0xFF2F6FDE);
  static const success = Color(0xFF1E8E55);

  static Color get primary => isDark ? primaryOnDark : brandGreen;

  static Color get primarySoft =>
      isDark ? const Color(0xFF223229) : const Color(0xFFBEE2CC);

  static Color get successSoft =>
      isDark ? const Color(0xFF1F3328) : const Color(0xFFE3F5EA);

  static Color get background => isDark ? darkBackground : lightBackground;

  static Color get surface => isDark ? darkSurface : Colors.white;

  static Color get border =>
      isDark ? const Color(0xFF2A3A31) : const Color(0xFFE2E8E4);

  static Color get textDark =>
      isDark ? const Color(0xFFE6EEE9) : const Color(0xFF1C2B23);

  static Color get dangerSoft =>
      isDark ? const Color(0xFF3A1F1F) : const Color(0xFFFCE4E4);

  static Color get warningSoft =>
      isDark ? const Color(0xFF3A2E1A) : const Color(0xFFFFF1DD);

  static Color get infoSoft =>
      isDark ? const Color(0xFF1C2A3F) : const Color(0xFFE3EEFB);
}
