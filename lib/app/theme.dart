import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Colour palette for The Last Delivery: dark navy night sky with neon
/// cyan / purple accents.
abstract final class AppColors {
  static const Color night = Color(0xFF050916);
  static const Color navy = Color(0xFF0A1330);
  static const Color navyLight = Color(0xFF15214A);
  static const Color panel = Color(0xCC0C1736);
  static const Color cyan = Color(0xFF22F2FF);
  static const Color purple = Color(0xFFB04DFF);
  static const Color magenta = Color(0xFFFF3DB8);
  static const Color amber = Color(0xFFFFC34D);
  static const Color danger = Color(0xFFFF4D6D);
  static const Color textPrimary = Color(0xFFE8F6FF);
  static const Color textMuted = Color(0xFF7F8DB3);
  static const Color textFaint = Color(0xFF46557F);
}

/// System fonts only: no font files are downloaded at runtime and nothing
/// extra is bundled. Avenir Next and Menlo ship with every iPhone; Android
/// falls back to Roboto and its built-in monospace.
abstract final class AppFonts {
  static const String display = 'Avenir Next';
  static const String mono = 'Menlo';

  /// Menlo is Apple-only. Android resolves 'monospace' to its sans mono
  /// (Droid Sans Mono); it must come before 'Courier', which Android
  /// aliases to a serif typewriter face.
  static const List<String> monoFallback = <String>['monospace', 'Courier'];
  static const List<String> fallback = <String>['Helvetica Neue', 'Roboto'];
}

/// Shared text styles. Use these instead of ad-hoc TextStyles so every
/// screen keeps the same typographic rhythm.
abstract final class AppText {
  static const TextStyle hero = TextStyle(
    fontFamily: AppFonts.display,
    fontFamilyFallback: AppFonts.fallback,
    fontSize: 46,
    height: 0.95,
    fontWeight: FontWeight.w800,
    letterSpacing: 3,
    color: AppColors.textPrimary,
  );

  static const TextStyle title = TextStyle(
    fontFamily: AppFonts.display,
    fontFamilyFallback: AppFonts.fallback,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    letterSpacing: 4,
    color: AppColors.textPrimary,
  );

  static const TextStyle button = TextStyle(
    fontFamily: AppFonts.display,
    fontFamilyFallback: AppFonts.fallback,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    letterSpacing: 3,
    color: AppColors.textPrimary,
  );

  static const TextStyle body = TextStyle(
    fontFamily: AppFonts.display,
    fontFamilyFallback: AppFonts.fallback,
    fontSize: 15,
    height: 1.45,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
  );

  static const TextStyle label = TextStyle(
    fontFamily: AppFonts.mono,
    fontFamilyFallback: AppFonts.monoFallback,
    fontSize: 11,
    fontWeight: FontWeight.w500,
    letterSpacing: 2.5,
    color: AppColors.textMuted,
  );
}

/// Glow helpers used by text and panels.
abstract final class AppGlow {
  static List<Shadow> text(Color color, {double strength = 1}) => <Shadow>[
    Shadow(color: color.withValues(alpha: 0.9 * strength), blurRadius: 6),
    Shadow(color: color.withValues(alpha: 0.6 * strength), blurRadius: 18),
    Shadow(color: color.withValues(alpha: 0.35 * strength), blurRadius: 36),
  ];
}

abstract final class AppTheme {
  static const SystemUiOverlayStyle overlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: Brightness.dark, // iOS: light status bar content.
    statusBarIconBrightness: Brightness.light,
  );

  static ThemeData dark() {
    const ColorScheme scheme = ColorScheme.dark(
      primary: AppColors.cyan,
      secondary: AppColors.purple,
      tertiary: AppColors.magenta,
      surface: AppColors.navy,
      error: AppColors.danger,
      onPrimary: AppColors.night,
      onSecondary: AppColors.textPrimary,
      onSurface: AppColors.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.night,
      fontFamily: AppFonts.display,
      fontFamilyFallback: AppFonts.fallback,
      // No Material ink ripples anywhere: every control is custom drawn.
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      textTheme: const TextTheme(
        displayLarge: AppText.hero,
        titleLarge: AppText.title,
        bodyMedium: AppText.body,
        labelSmall: AppText.label,
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.cyan,
      ),
      // Page transitions are provided by NeonPageRoute (app/routes.dart).
    );
  }
}
