import 'package:material_ui/material_ui.dart';

abstract final class AppTheme {
  static const defaultSeed = Color(0xFFE0607E); // warm rose

  static ThemeData light([Color seed = defaultSeed]) => _build(Brightness.light, seed);
  static ThemeData dark([Color seed = defaultSeed]) => _build(Brightness.dark, seed);

  static ThemeData _build(Brightness brightness, Color seed) {
    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      cardTheme: const CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
      ),
    );
  }
}
