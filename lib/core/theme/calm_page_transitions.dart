import 'package:material_ui/material_ui.dart';

/// A slow cross-fade between screens. Screens are transparent (the mood gradient lives behind the
/// whole app), so the old page must fade out while the new one fades in, or they would overlap.
class CalmPageTransitionsBuilder extends PageTransitionsBuilder {
  const CalmPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: CurvedAnimation(
        parent: animation,
        curve: _curve,
        reverseCurve: Curves.easeInCubic,
      ),
      child: FadeTransition(
        opacity: ReverseAnimation(
          CurvedAnimation(parent: secondaryAnimation, curve: _curve),
        ),
        child: child,
      ),
    );
  }

  static const _curve = Cubic(0.2, 0, 0, 1);

  @override
  Duration get transitionDuration => const Duration(milliseconds: 260);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 220);
}
