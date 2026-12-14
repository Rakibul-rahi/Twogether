import 'package:material_ui/material_ui.dart';

/// WCAG contrast ratio between two opaque colours (1 to 21). Text needs 4.5, large text and icons 3.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}
