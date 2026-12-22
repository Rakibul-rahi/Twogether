import 'package:material_ui/material_ui.dart';

/// Base palette ("Afterglow"): a deep plum-ink canvas, cream-violet text, one heart-pink accent. Never pure black
/// or pure white in the dark theme. Mood colours are in mood_palette.dart.
abstract final class AppColors {
  // Light ("Daylight"): warm paper with a violet-tinted ink.
  static const lightBackground = Color(0xFFFBF8F4);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceRaised = Color(0xFFF4EFF6);
  static const lightText = Color(0xFF1A1226);
  static const lightTextSecondary = Color(0xFF5E5470);

  /// The hairline around cards and fields on light surfaces.
  static const lightLine = Color(0x1F1A1226);

  // Dark: plum-ink, layered by tone rather than shadow.
  static const darkBackground = Color(0xFF0C0718);
  static const darkBackgroundElevated = Color(0xFF130B24);
  static const darkSurface = Color(0xFF1A1030);
  static const darkSurfaceRaised = Color(0xFF231640);
  static const darkSurfaceHigh = Color(0xFF2E1E52);
  static const darkText = Color(0xFFF7F3FF);
  static const darkTextSecondary = Color(0xFFB7ABC9);

  /// Meta text only (timestamps, counters): 4.9:1 on [darkBackground].
  static const darkTextTertiary = Color(0xFF857A9B);

  /// Hairlines on dark surfaces. Cards use [darkLineStrong] so they still separate on an OLED screen in daylight.
  static const darkLine = Color(0x14FFFFFF);
  static const darkLineStrong = Color(0x24FFFFFF);

  /// Brand: the night violet behind the logo (also the native launch screen colour) and its heart.
  static const brandNight = Color(0xFF1B0A4B);
  static const brandHeart = Color(0xFFFF5FA0);

  /// The heart accent: the only saturated colour of the neutral look. [heart] fills in dark mode, [heartDeep] in
  /// light mode, [heartSoft] is the light end of the dark gradient.
  static const heart = brandHeart;
  static const heartDeep = Color(0xFFE8478A);
  static const heartLight = Color(0xFFFF8CBB);
  static const heartSoft = Color(0xFFFFB1CE);

  /// The no-mood button fill (light end → deep end), deep enough for white text (≥ 4:1 at both ends).
  static const heartFill = Color(0xFFDB3D84);
  static const heartFillDeep = Color(0xFFC93374);

  /// Text on a heart fill. White on heart pink is only 2.8:1 (3.7:1 on [heartDeep]); this plum is ~6:1.
  static const onHeart = lightText;

  /// Used when no mood is active.
  static const neutralAccent = heart;
  static const error = Color(0xFFBA3B4A);
  static const errorDark = Color(0xFFFF6B7A);
}
