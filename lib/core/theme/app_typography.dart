import 'package:material_ui/material_ui.dart';

/// Editorial serif (Fraunces) for headings, clean sans (Inter) for everything else.
/// Both are bundled variable fonts (assets/fonts): weight is set through the `wght` axis so any
/// weight renders correctly on Android and iOS, and nothing is downloaded at runtime.
abstract final class AppTypography {
  static const display = 'Fraunces';
  static const body = 'Inter';

  /// Bangla has no glyphs in Fraunces or Inter: these bundled Noto faces take over for it, serif for serif and
  /// sans for sans (instead of whatever system font the phone has).
  static const displayFallback = ['Noto Serif Bengali'];
  static const bodyFallback = ['Noto Sans Bengali'];

  static TextStyle _serif(
    double size,
    double weight, {
    double height = 1.15,
    double letterSpacing = -0.4,
  }) => TextStyle(
    fontFamily: display,
    fontFamilyFallback: displayFallback,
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

  static TextStyle _sans(
    double size,
    double weight, {
    double height = 1.45,
    double letterSpacing = 0,
  }) => TextStyle(
    fontFamily: body,
    fontFamilyFallback: bodyFallback,
    fontSize: size,
    fontWeight: _nearest(weight),
    height: height,
    letterSpacing: letterSpacing,
    fontVariations: [
      FontVariation('wght', weight),
      FontVariation('opsz', size.clamp(14, 32).toDouble()),
    ],
  );

  static FontWeight _nearest(double w) =>
      FontWeight.values[((w / 100).round().clamp(1, 9)) - 1];

  /// The full Material text theme, coloured for the current brightness.
  ///
  /// Serif carries feeling (greetings, questions, letters, results: display and headline styles); sans carries
  /// action (titles, buttons, labels, navigation). Display sizes stop at 40 so they still fit at large text scales.
  static TextTheme textTheme({required Color text, required Color secondary}) =>
      TextTheme(
        displayLarge: _serif(
          40,
          500,
          height: 1.08,
          letterSpacing: -0.6,
        ).copyWith(color: text),
        displayMedium: _serif(
          32,
          500,
          height: 1.12,
          letterSpacing: -0.4,
        ).copyWith(color: text), // partner mood, big numbers
        displaySmall: _serif(
          26,
          500,
          height: 1.18,
          letterSpacing: -0.2,
        ).copyWith(color: text),
        headlineLarge: _serif(30, 500, height: 1.15).copyWith(color: text),
        headlineMedium: _serif(
          26,
          500,
          height: 1.18,
          letterSpacing: -0.2,
        ).copyWith(color: text), // screen titles
        headlineSmall: _serif(
          21,
          500,
          height: 1.25,
          letterSpacing: 0,
        ).copyWith(color: text), // questions, prompts
        titleLarge: _sans(
          20,
          600,
          height: 1.3,
          letterSpacing: -0.1,
        ).copyWith(color: text), // app bars, card titles
        titleMedium: _sans(17, 600, height: 1.35).copyWith(color: text),
        titleSmall: _sans(14, 600).copyWith(color: text),
        bodyLarge: _sans(16, 400, height: 1.5).copyWith(color: text),
        bodyMedium: _sans(14, 400, height: 1.55).copyWith(color: text),
        bodySmall: _sans(12, 400).copyWith(color: secondary),
        // Buttons. 14, not the 15 of the Afterglow spec: two buttons side by side must fit a small phone.
        labelLarge: _sans(
          14,
          600,
          height: 1.2,
          letterSpacing: 0.1,
        ).copyWith(color: text),
        labelMedium: _sans(13, 600).copyWith(color: text), // chips
        labelSmall: _sans(
          12,
          500,
          letterSpacing: 0.2,
        ).copyWith(color: secondary),
      );

  /// Small uppercase section labels ("TODAY'S QUESTION").
  static TextStyle overline(Color color) =>
      _sans(11, 600, height: 1.2, letterSpacing: 0.9).copyWith(color: color);

  /// Timers, scores and counters: figures that don't jump as they change.
  static const tabular = [FontFeature.tabularFigures()];
}
