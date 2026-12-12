import 'package:material_ui/material_ui.dart';

/// Editorial serif (Fraunces) for headings, clean sans (Inter) for everything else.
/// Both are bundled variable fonts (assets/fonts): weight is set through the `wght` axis so any
/// weight renders correctly on Android and iOS, and nothing is downloaded at runtime.
abstract final class AppTypography {
  static const display = 'Fraunces';
  static const body = 'Inter';

  static TextStyle _serif(double size, double weight, {double height = 1.15, double letterSpacing = -0.4}) => TextStyle(
        fontFamily: display,
        fontSize: size,
        fontWeight: _nearest(weight),
        height: height,
        letterSpacing: letterSpacing,
        fontVariations: [
          FontVariation('wght', weight),
          FontVariation('opsz', size.clamp(9, 144).toDouble()),
          const FontVariation('SOFT', 60), // rounder, friendlier terminals
          const FontVariation('WONK', 0),
        ],
      );

  static TextStyle _sans(double size, double weight, {double height = 1.45, double letterSpacing = 0}) => TextStyle(
        fontFamily: body,
        fontSize: size,
        fontWeight: _nearest(weight),
        height: height,
        letterSpacing: letterSpacing,
        fontVariations: [FontVariation('wght', weight), FontVariation('opsz', size.clamp(14, 32).toDouble())],
      );

  static FontWeight _nearest(double w) => FontWeight.values[((w / 100).round().clamp(1, 9)) - 1];

  /// The full Material text theme, coloured for the current brightness.
  static TextTheme textTheme({required Color text, required Color secondary}) => TextTheme(
        displayLarge: _serif(48, 500).copyWith(color: text),
        displayMedium: _serif(40, 500).copyWith(color: text), // partner mood, big numbers
        displaySmall: _serif(34, 500).copyWith(color: text),
        headlineLarge: _serif(32, 500).copyWith(color: text),
        headlineMedium: _serif(28, 500).copyWith(color: text), // screen titles
        headlineSmall: _serif(24, 500).copyWith(color: text),
        titleLarge: _serif(20, 500, height: 1.25, letterSpacing: -0.2).copyWith(color: text), // card titles
        titleMedium: _sans(16, 600).copyWith(color: text),
        titleSmall: _sans(14, 600).copyWith(color: text),
        bodyLarge: _sans(16, 400).copyWith(color: text),
        bodyMedium: _sans(14, 400).copyWith(color: text),
        bodySmall: _sans(12, 400).copyWith(color: secondary),
        labelLarge: _sans(14, 600, letterSpacing: 0.1).copyWith(color: text), // buttons
        labelMedium: _sans(13, 600).copyWith(color: text), // chips
        labelSmall: _sans(12, 500, letterSpacing: 0.2).copyWith(color: secondary),
      );
}
