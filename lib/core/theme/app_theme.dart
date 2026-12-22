import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/mood/domain/mood.dart';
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

/// Corners stay between 10 and 28. The one exception is the 6 px "tail" corner of a chat bubble.
abstract final class AppRadius {
  static const badge = 10.0;
  static const input = 16.0;
  static const button = 16.0;
  static const bubble = 20.0;
  static const bubbleTail = 6.0;
  static const card = 24.0;
  static const hero = 28.0;
  static const sheet = 28.0;
  static const pill = 999.0;
}

/// Quiet motion: short fades with a small rise, one curve for everything.
abstract final class AppMotion {
  /// Press, toggle, chip.
  static const fast = Duration(milliseconds: 120);

  /// Page fade and rise, banners, cards appearing.
  static const base = Duration(milliseconds: 200);

  /// Sheets sliding in.
  static const slow = Duration(milliseconds: 320);

  static const calm = base;
  static const press = fast;

  /// The whole app blending into a new mood: slower than [base] so it reads as light changing.
  static const mood = Duration(milliseconds: 350);
  static const breathe = Duration(milliseconds: 3200);
  static const curve = Cubic(0.2, 0, 0, 1);
}

abstract final class AppShadows {
  /// Low-opacity, large-blur: depth without edges. In dark mode a faint glow of [tint] instead. Not for cards,
  /// lists or fields (they are flat with a hairline): only for what floats (sheets) and the quiz result's glow.
  static List<BoxShadow> soft(Brightness b, {Color? tint}) =>
      b == Brightness.dark
      ? [
          BoxShadow(
            color: (tint ?? Colors.black).withValues(
              alpha: tint == null ? 0.35 : 0.16,
            ),
            blurRadius: 40,
            offset: const Offset(0, 12),
          ),
        ]
      : [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 32,
            offset: const Offset(0, 12),
          ),
        ];
}

abstract final class AppTheme {
  static final _cache = <(Mood?, Brightness), ThemeData>{};

  /// The theme of [mood], built once and kept: cheap enough to wrap one person's card in their own mood.
  static final _games = <Brightness, ThemeData>{};

  /// The games' fixed theme (see GameTheme).
  static ThemeData game(Brightness b) =>
      _games.putIfAbsent(b, () => build(b, MoodTheme.games));

  /// The app's own look with no mood (heart pink): for things that must not change with anyone's mood but are
  /// not inside a game, like the game cards on the Together tab.
  static ThemeData neutral(Brightness b) => forMood(null, b);

  static ThemeData forMood(Mood? mood, Brightness b) =>
      _cache.putIfAbsent((mood, b), () => build(b, MoodTheme.forMood(mood)));

  /// The theme for [brightness], tinted by [mood] (the neutral look when it's [MoodTheme.neutral]).
  static ThemeData build(Brightness brightness, [MoodTheme? moodTheme]) {
    final dark = brightness == Brightness.dark;
    final mood = moodTheme ?? MoodTheme.neutral;
    final palette = mood.palette(brightness);
    final accent = palette.accent; // fills
    final ink = palette.ink; // the accent as text and icons
    final text = dark ? AppColors.darkText : AppColors.lightText;
    final secondary = palette.quiet;
    final surface = palette.surface;
    final raised = palette.raised;
    final background = palette.base;

    final seeded = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    );
    final scheme = seeded.copyWith(
      primary: ink,
      onPrimary:
          contrastRatio(Colors.white, ink) >
              contrastRatio(AppColors.lightText, ink)
          ? Colors.white
          : AppColors.lightText,
      surface: background,
      onSurface: text,
      onSurfaceVariant: secondary,
      surfaceContainerLowest: surface,
      surfaceContainerLow: surface,
      surfaceContainer: surface,
      surfaceContainerHigh: raised,
      surfaceContainerHighest: raised,
      primaryContainer: accent.withValues(alpha: dark ? 0.22 : 0.14),
      onPrimaryContainer: text,
      // The selected tab and other quiet highlights: the accent itself, not the hue Material derives from it.
      secondaryContainer: Color.alphaBlend(
        accent.withValues(alpha: 0.16),
        raised,
      ),
      // Neutral: Material's deep tone of the heart (reads on a selected chip's scrim); a mood: its ink.
      onSecondaryContainer: mood.mood == null ? null : ink,
      outline: secondary.withValues(alpha: 0.4),
      outlineVariant: secondary.withValues(alpha: 0.16),
      error: palette.danger,
    );
    final textTheme = AppTypography.textTheme(text: text, secondary: secondary);
    const pill = StadiumBorder();
    const button = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(AppRadius.button)),
    );
    // Depth comes from tone and a hairline, not shadows.
    final line = dark ? AppColors.darkLine : AppColors.lightLine;
    final cardLine = palette.border.a == 0 ? line : palette.border;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      // Transparent: AnimatedGradientBackground (in the app shell) shows through every screen.
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: background,
      textTheme: textTheme,
      fontFamily: AppTypography.body,
      fontFamilyFallback: AppTypography.bodyFallback,
      splashFactory: InkSparkle.splashFactory,
      extensions: [mood, palette],
      // The floating tab bar (the app shell gives it its inset, corners and hairline): solid, no blur.
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        elevation: 0,
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        // No pill: the picked tab is the accent colour, with a dot above it (app shell).
        indicatorColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            size: 24,
            color: s.contains(WidgetState.selected)
                ? scheme.primary
                : secondary,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? textTheme.labelSmall?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w600,
                )
              : textTheme.labelSmall?.copyWith(color: secondary),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        // Page titles are the serif, as in the design. The main tabs make theirs bigger (TabTitle).
        titleTextStyle: textTheme.headlineSmall,
        systemOverlayStyle: dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: surface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.card)),
          side: BorderSide(color: cardLine),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: mood.onAccent(brightness),
          shape: button,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 28),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: text,
          shape: button,
          side: BorderSide(color: line),
          backgroundColor: dark ? raised : accent.withValues(alpha: 0.10),
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 28),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ink,
          shape: button,
          textStyle: textTheme.labelLarge,
        ),
      ),
      chipTheme: ChipThemeData(
        shape: pill,
        side: BorderSide.none,
        backgroundColor: raised,
        selectedColor: accent.withValues(alpha: dark ? 0.30 : 0.18),
        labelStyle: textTheme.labelMedium,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        // On a white card a white field would vanish: tint it with the accent.
        fillColor: dark
            ? raised
            : Color.alphaBlend(accent.withValues(alpha: 0.07), surface),
        border: OutlineInputBorder(
          borderRadius: const BorderRadius.all(
            Radius.circular(AppRadius.input),
          ),
          borderSide: BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.all(
            Radius.circular(AppRadius.input),
          ),
          borderSide: BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.all(
            Radius.circular(AppRadius.input),
          ),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: raised,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.hero)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: raised,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: dark ? AppColors.darkLineStrong : AppColors.lightLine,
        dragHandleSize: const Size(38, 4),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? raised : AppColors.lightText,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: dark ? AppColors.darkText : Colors.white,
        ),
        // Both snack bar backgrounds are dark.
        actionTextColor: mood.ink(Brightness.dark),
        shape: const StadiumBorder(),
      ),
      listTileTheme: ListTileThemeData(
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.input)),
        ),
        iconColor: secondary,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CalmPageTransitionsBuilder(),
          TargetPlatform.iOS: CalmPageTransitionsBuilder(),
          TargetPlatform.windows: CalmPageTransitionsBuilder(),
          TargetPlatform.macOS: CalmPageTransitionsBuilder(),
          TargetPlatform.linux: CalmPageTransitionsBuilder(),
        },
      ),
      dividerTheme: const DividerThemeData(
        color: Colors.transparent,
        space: 0,
        thickness: 0,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? accent
              : secondary.withValues(alpha: 0.35),
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
    );
  }

  static ThemeData light([MoodTheme? mood]) => build(Brightness.light, mood);
  static ThemeData dark([MoodTheme? mood]) => build(Brightness.dark, mood);
}
