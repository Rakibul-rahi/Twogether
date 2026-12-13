import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';

/// The first screen: night violet with a softly beating, glowing heart, matching the native launch screen
/// so there is no flash between them. Holds still when the system asks for reduced motion.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final heart = DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: AppColors.brandHeart.withValues(alpha: 0.55),
            blurRadius: 70,
            spreadRadius: 6,
          ),
        ],
      ),
      child: const Icon(
        Icons.favorite_rounded,
        size: 96,
        color: AppColors.brandHeart,
      ),
    );
    return Scaffold(
      backgroundColor: AppColors.brandNight,
      body: Center(
        child: Semantics(
          label: 'Twogether is loading',
          child: reduce
              ? heart
              : heart
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .scale(
                      begin: const Offset(0.94, 0.94),
                      end: const Offset(1.06, 1.06),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeInOut,
                    ),
        ),
      ),
    );
  }
}
