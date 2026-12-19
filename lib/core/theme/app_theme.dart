import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_typography.dart';
import 'calm_page_transitions.dart';
import 'contrast.dart';
import 'mood_theme.dart';

/// Spacing scale. Use these, not loose numbers.
abstract final class AppSpacing {
  static const xxs = 4.0;
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const xxl = 48.0;

  /// Side padding of a screen; wider on tablets.
  static double screenPadding(double width) => width >= 600 ? 24 : 20;

  /// Content never gets wider than this, so tablets and landscape stay calm.
  static const maxContentWidth = 560.0;
}

abstract final class AppRadius {
  static const input = 16.0;
  static const card = 24.0;
  static const hero = 28.0;
  static const pill = 999.0;
}

abstract final class AppMotion {
  static const calm = Duration(milliseconds: 400);
  static const mood = Duration(milliseconds: 800);
  static const press = Duration(milliseconds: 160);
  static const breathe = Duration(milliseconds: 3200);
  static const curve = Curves.easeOutCubic;
}

abstract final class AppShadows {
  /// Low-opacity, large-blur: depth without edges. In dark mode a faint glow of [tint] instead.
  static List<BoxShadow> soft(Brightness b, {Color? tint}) => b == Brightness.dark
      ? [BoxShadow(color: (tint ?? Colors.black).withValues(alpha: tint == null ? 0.35 : 0.16), blurRadius: 40, offset: const Offset(0, 12))]
      : [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 32, offset: const Offset(0, 12))];
}

abstract final class AppTheme {
  /// The theme for [brightness], tinted by [mood] (the neutral look when it's [MoodTheme.neutral]).
  static ThemeData build(Brightness brightness, [MoodTheme mood = MoodTheme.neutral]) {
    final dark = brightness == Brightness.dark;
    final accent = mood.accentFor(brightness); // fills
    final ink = mood.ink(brightness); // the accent as text and icons
    final text = dark ? AppColors.darkText : AppColors.lightText;
    final secondary = mood.quiet(brightness);
    final surface = dark ? AppColors.darkSurface : AppColors.lightSurface;
    final background = dark ? AppColors.darkBackground : AppColors.lightBackground;

    final scheme = ColorScheme.fromSeed(seedColor: accent, brightness: brightness).copyWith(
      primary: ink,
      onPrimary: contrastRatio(Colors.white, ink) > contrastRatio(AppColors.lightText, ink) ? Colors.white : AppColors.lightText,
      surface: background,
      onSurface: text,
      onSurfaceVariant: secondary,
      surfaceContainerLowest: surface,
      surfaceContainerLow: surface,
      surfaceContainer: surface,
      surfaceContainerHigh: dark ? AppColors.darkSurfaceRaised : surface,
      surfaceContainerHighest: dark ? AppColors.darkSurfaceRaised : surface,
      primaryContainer: accent.withValues(alpha: dark ? 0.22 : 0.14),
      onPrimaryContainer: text,
      outline: secondary.withValues(alpha: 0.4),
      outlineVariant: secondary.withValues(alpha: 0.16),
      error: mood.danger(brightness),
    );
    final textTheme = AppTypography.textTheme(text: text, secondary: secondary);
    const pill = StadiumBorder();

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      // Transparent: AnimatedGradientBackground (in the app shell) shows through every screen.
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: background,
      textTheme: textTheme,
      fontFamily: AppTypography.body,
      splashFactory: InkSparkle.splashFactory,
      extensions: [mood],
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        systemOverlayStyle: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: surface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppRadius.card))),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: mood.onAccent(brightness),
          shape: pill,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 28),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: text,
          shape: pill,
          side: BorderSide.none,
          backgroundColor: dark ? AppColors.darkSurfaceRaised : accent.withValues(alpha: 0.10),
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 28),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: ink, shape: pill, textStyle: textTheme.labelLarge),
      ),
      chipTheme: ChipThemeData(
        shape: pill,
        side: BorderSide.none,
        backgroundColor: dark ? AppColors.darkSurfaceRaised : surface,
        selectedColor: accent.withValues(alpha: dark ? 0.30 : 0.18),
        labelStyle: textTheme.labelMedium,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        // On a white card a white field would vanish: tint it with the accent.
        fillColor: dark ? AppColors.darkSurfaceRaised : Color.alphaBlend(accent.withValues(alpha: 0.07), surface),
        border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(AppRadius.input)), borderSide: BorderSide.none),
        enabledBorder: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(AppRadius.input)), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.input)),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: dark ? AppColors.darkSurfaceRaised : surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppRadius.hero))),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: dark ? AppColors.darkSurfaceRaised : surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.hero))),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? AppColors.darkSurfaceRaised : AppColors.lightText,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: dark ? AppColors.darkText : Colors.white),
        // Both snack bar backgrounds are dark.
        actionTextColor: mood.ink(Brightness.dark),
        shape: const StadiumBorder(),
      ),
      listTileTheme: ListTileThemeData(
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppRadius.input))),
        iconColor: secondary,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: CalmPageTransitionsBuilder(),
        TargetPlatform.iOS: CalmPageTransitionsBuilder(),
        TargetPlatform.windows: CalmPageTransitionsBuilder(),
        TargetPlatform.macOS: CalmPageTransitionsBuilder(),
        TargetPlatform.linux: CalmPageTransitionsBuilder(),
      }),
      dividerTheme: const DividerThemeData(color: Colors.transparent, space: 0, thickness: 0),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? accent : secondary.withValues(alpha: 0.35),
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
    );
  }

  static ThemeData light([MoodTheme mood = MoodTheme.neutral]) => build(Brightness.light, mood);
  static ThemeData dark([MoodTheme mood = MoodTheme.neutral]) => build(Brightness.dark, mood);
}
