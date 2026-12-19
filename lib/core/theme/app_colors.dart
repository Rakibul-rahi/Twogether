import 'package:material_ui/material_ui.dart';

/// Base palette: the neutral, warm surfaces the whole app sits on. Mood colours are in mood_palette.dart.
abstract final class AppColors {
  // Light: warm ivory
  static const lightBackground = Color(0xFFFBF7F4);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightText = Color(0xFF2A2220);
  static const lightTextSecondary = Color(0xFF7A6C68);

  // Dark: a candle-lit room. Warm charcoal, never pure black.
  static const darkBackground = Color(0xFF141210);
  static const darkSurface = Color(0xFF1D1A17);
  static const darkSurfaceRaised = Color(0xFF262220);
  static const darkText = Color(0xFFF3EBE6);
  static const darkTextSecondary = Color(0xFFA89B95);

  /// Brand: the night violet behind the logo (also the native launch screen colour) and its heart.
  static const brandNight = Color(0xFF1B0A4B);
  static const brandHeart = Color(0xFFFF5FA0);

  /// Used when no mood is active.
  static const neutralAccent = Color(0xFFD9647E);
  static const error = Color(0xFFBA3B3B);
}
