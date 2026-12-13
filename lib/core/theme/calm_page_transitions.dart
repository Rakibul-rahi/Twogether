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
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic),
      child: FadeTransition(
        opacity: ReverseAnimation(CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeOutCubic)),
        child: child,
      ),
    );
  }

  @override
  Duration get transitionDuration => const Duration(milliseconds: 400);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 300);
}
