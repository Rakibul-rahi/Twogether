import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/quiz_theme.dart';
import '../../../../core/widgets/pressable.dart';

/// One answer choice: swells with a soft glow and a tick when picked, with a light haptic.
class QuizOptionTile extends StatelessWidget {
  const QuizOptionTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = QuizTheme.of(context);
    final reduce = MediaQuery.disableAnimationsOf(context);
    final duration = reduce ? Duration.zero : QuizTheme.selectDuration;
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Pressable(
        scale: QuizTheme.pressedScale,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedScale(
          scale: selected ? QuizTheme.selectedScale : 1,
          duration: duration,
          curve: QuizTheme.curve,
          child: AnimatedContainer(
            duration: duration,
            curve: QuizTheme.curve,
            constraints: const BoxConstraints(
              minHeight: QuizTheme.optionMinHeight,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: selected ? q.optionSelectedFill : q.optionFill,
              borderRadius: BorderRadius.circular(QuizTheme.optionRadius),
              border: Border.all(
                color: selected ? q.optionSelectedBorder : q.optionBorder,
                width: selected
                    ? QuizTheme.optionSelectedBorderWidth
                    : QuizTheme.optionBorderWidth,
              ),
              boxShadow: selected ? q.optionGlow : const [],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(label, style: theme.textTheme.titleMedium),
                ),
                const SizedBox(width: AppSpacing.sm),
                AnimatedSwitcher(
                  duration: duration,
                  child: Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    key: ValueKey(selected),
                    color: selected
                        ? q.accent
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
