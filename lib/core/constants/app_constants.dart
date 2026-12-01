import 'package:flutter/material.dart';

/// Palet warna netral untuk satu mode tampilan (terang atau gelap).
class AppPalette {
  final Color primary;
  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color textPrimary;
  final Color textSecondary;
  final Color textHint;
  final Color divider;

  const AppPalette({
    required this.primary,
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.textPrimary,
    required this.textSecondary,
    required this.textHint,
    required this.divider,
  });

  static const light = AppPalette(
    primary: Color(0xFF3B5BFE),
    bg: Color(0xFFF8FAFF),
    surface: Colors.white,
    surfaceAlt: Color(0xFFF1F4FF),
    textPrimary: Color(0xFF111827),
    textSecondary: Color(0xFF6B7280),
    textHint: Color(0xFF9CA3AF),
    divider: Color(0xFFE5E7EB),
  );

  // Mode gelap: latar navy gelap (bukan hitam pekat) agar warna brand tetap
  // hidup; primary dinaikkan kecerahannya supaya kontras teks tetap >= 4.5:1.
  static const dark = AppPalette(
    primary: Color(0xFF5B78FF),
    bg: Color(0xFF0E1220),
    surface: Color(0xFF181D2F),
    surfaceAlt: Color(0xFF20263B),
    textPrimary: Color(0xFFF1F3F9),
    textSecondary: Color(0xFFA6AEC6),
    textHint: Color(0xFF717A96),
    divider: Color(0xFF2A3150),
  );
}

class AppColors {
  /// Diatur oleh ThemeViewModel. Warna netral di bawah mengikuti nilai ini.
  static bool isDark = false;
  static AppPalette get palette => isDark ? AppPalette.dark : AppPalette.light;

  static Color get primary => palette.primary;
  static const Color primaryDark = Color(0xFF1E3A8A);
  static const Color primaryLight = Color(0xFF8FA4FF);
  static const Color accent = Color(0xFFFB7185);
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFEF4444);
  static const Color info = Color(0xFF06B6D4);

  static Color get bg => palette.bg;
  static Color get surface => palette.surface;
  static Color get surfaceAlt => palette.surfaceAlt;
  static Color get textPrimary => palette.textPrimary;
  static Color get textSecondary => palette.textSecondary;
  static Color get textHint => palette.textHint;
  static Color get divider => palette.divider;

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF3B5BFE), Color(0xFF6D7BFB)],
  );

  static const LinearGradient successGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF10B981), Color(0xFF34D399)],
  );

  static const LinearGradient warningGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF59E0B), Color(0xFFFBBF24)],
  );

  static const LinearGradient accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFB7185), Color(0xFFF472B6)],
  );

  static const LinearGradient infoGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF06B6D4), Color(0xFF22D3EE)],
  );
}

class AppStrings {
  static const String appName = 'SkripsiKita';
  static const String tagline = 'Skripsimu, perjalanan kita.';
}

class AppSpacing {
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
  static const double xxl = 48.0;
}
