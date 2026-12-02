import 'package:flutter/material.dart';

/// The ONLY place colour values live. Phase 8 (Trisomy): the awareness blue and sun yellow of World Down
/// Syndrome Day, with coral and mint as playful partners; soft blue-white surfaces keep screens calm and
/// readable for staff. Getters, not consts, so a future per-center colour can override them.
class AppColors {
  AppColors._();

  static Color get primary => const Color(0xFF3557C9);
  static Color get primaryDark => const Color(0xFF9DB4FF);
  static Color get accent => const Color(0xFFF5B82E);
  static Color get surfaceLight => const Color(0xFFF7F8FD);
  static Color get surfaceDark => const Color(0xFF121522);
  static Color get cardLight => const Color(0xFFFFFFFF);
  static Color get cardDark => const Color(0xFF1C2133);
  static Color get danger => const Color(0xFFC9423A);
  static Color get success => const Color(0xFF2E8B5E);
  static Color get warning => const Color(0xFFB7791F);
  static Color get mutedLight => const Color(0xFF636A80);
  static Color get mutedDark => const Color(0xFFA9AFC4);

  /// Playful partners of the palette (the app icon uses sun, coral and mint).
  static Color get sage => const Color(0xFF4FBFA8);
  static Color get sand => const Color(0xFFFFC38B);
  static Color get sea => const Color(0xFF5BA8F0);
  static Color get coral => const Color(0xFFF27A5E);
  static Color get lilac => const Color(0xFF9B7FE0);

  /// Dark ink for faces drawn on the bright brand colours.
  static Color get ink => const Color(0xFF1F2A55);

  /// Cartoon characters of the portals (phase 8): the owl (owner), the bunny (staff); the bear keeps its own fur.
  static Color get owlBody => const Color(0xFF7B63D6);
  static Color get owlBelly => const Color(0xFFE9E2FF);
  static Color get bunnyFur => const Color(0xFFFFFFFF);
  static Color get bunnyShade => const Color(0xFFE3E8F7);
  static Color get blush => const Color(0xFFFF9AA8);

  /// Neon glow colours, strongest first (used with blur, never as flat fills of large areas).
  static List<Color> get neon => [const Color(0xFF4D7CFF), const Color(0xFFFFC93C), const Color(0xFFFF6FA3), const Color(0xFF3FE0C5), const Color(0xFFB18CFF)];

  /// Celebration confetti, in brand colours.
  static List<Color> get confetti => [primary, accent, coral, sage, sea, lilac];

  /// Development team card colours, by the name stored on the server (never a raw value).
  static Color team(String name) => switch (name) {
        'sea' => sea,
        'sun' => accent,
        'sage' => sage,
        'sand' => warning,
        'coral' => coral,
        _ => primary,
      };
}
