import 'package:flutter/material.dart';

/// The ONLY place colour values live. Calm and warm, made for families and clinics:
/// a soft teal primary (care, calm), a warm sun accent (progress, celebration), off-white surfaces.
/// Getters, not consts, so a future per-center colour can override them.
class AppColors {
  AppColors._();

  static Color get primary => const Color(0xFF2F7D7A);
  static Color get primaryDark => const Color(0xFF7CC7C2);
  static Color get accent => const Color(0xFFE9A23B);
  static Color get surfaceLight => const Color(0xFFFAF8F4);
  static Color get surfaceDark => const Color(0xFF141A1A);
  static Color get cardLight => const Color(0xFFFFFFFF);
  static Color get cardDark => const Color(0xFF1D2525);
  static Color get danger => const Color(0xFFC2453D);
  static Color get success => const Color(0xFF3E8E5B);
  static Color get warning => const Color(0xFFB7791F);
  static Color get mutedLight => const Color(0xFF6B7170);
  static Color get mutedDark => const Color(0xFFA9B1B0);

  static Color get sage => const Color(0xFF8FB9A8);
  static Color get sand => const Color(0xFFF2C894);
  static Color get sea => const Color(0xFF5FA8A3);

  /// Celebration confetti, in brand colours.
  static List<Color> get confetti => [primary, accent, sage, sand, sea];

  /// Development team card colours, by the name stored on the server (never a raw value).
  static Color team(String name) => switch (name) {
        'sea' => sea,
        'sun' => accent,
        'sage' => sage,
        'sand' => warning,
        _ => primary,
      };
}
