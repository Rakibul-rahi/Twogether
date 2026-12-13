import 'package:material_ui/material_ui.dart';

/// Base palette: the neutral, warm surfaces the whole app sits on. Mood colours are below.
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

/// A mood's raw colours: a soft two-stop gradient and one accent for buttons, chip and glow.
class MoodColors {
  const MoodColors(this.start, this.end, this.accent);

  final Color start;
  final Color end;
  final Color accent;

  /// No mood set yet.
  static const neutral = MoodColors(Color(0xFFFBF7F4), Color(0xFFF3E9E6), AppColors.neutralAccent);

  static const happy = MoodColors(Color(0xFFFFD7B0), Color(0xFFFBE79A), Color(0xFFE3A02F));
  static const loved = MoodColors(Color(0xFFF6B1C3), Color(0xFFFAD0E1), Color(0xFFD4476F));
  static const calm = MoodColors(Color(0xFFBDEAD8), Color(0xFFCFEBEC), Color(0xFF3D9B89));
  static const tired = MoodColors(Color(0xFFD3C8F2), Color(0xFFAEB5E8), Color(0xFF6B66C0));
  static const sad = MoodColors(Color(0xFFB2C8E6), Color(0xFF9FAEC4), Color(0xFF5A79A4));
  static const excited = MoodColors(Color(0xFFFFA08C), Color(0xFFFFBC6B), Color(0xFFEE5C3B));
  static const missing = MoodColors(Color(0xFFE6BAB2), Color(0xFFFBECD9), Color(0xFFB5706A));
  static const angry = MoodColors(Color(0xFF9A4545), Color(0xFFD27A55), Color(0xFFA5342D));
}
