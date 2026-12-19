import 'package:material_ui/material_ui.dart';

/// WCAG contrast ratio between two opaque colours (1 to 21). Text needs 4.5, large text and icons 3.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// [color] moved toward [toward] only as far as it takes to read on every one of [behind] (all opaque).
Color readableOn(
  Iterable<Color> behind,
  Color color, {
  required Color toward,
  double ratio = 4.8,
}) {
  for (var t = 0.0; t < 1; t += 0.05) {
    final c = Color.lerp(color, toward, t)!;
    if (behind.every((back) => contrastRatio(c, back) >= ratio)) return c;
  }
  return toward;
}
