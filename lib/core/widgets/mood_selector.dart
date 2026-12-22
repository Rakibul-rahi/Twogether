import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/mood/domain/mood.dart';
import '../theme/app_theme.dart';
import '../theme/mood_theme.dart';
import 'pressable.dart';

/// A horizontal row of large mood cards. The chosen one grows and glows in its own colour; the
/// others stay quiet. Tapping selects with a soft haptic and centres the card.
class MoodSelector extends StatelessWidget {
  const MoodSelector({
    super.key,
    required this.selected,
    required this.onChanged,
    this.moods = Mood.values,
  });

  final Mood? selected;
  final ValueChanged<Mood> onChanged;
  final List<Mood> moods;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final cardWidth = (box.maxWidth * 0.34).clamp(112.0, 156.0);
        final cardHeight = cardWidth * 1.3;
        return SizedBox(
          height: cardHeight * 1.12 + AppSpacing.xl,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: EdgeInsets.symmetric(
              horizontal: (box.maxWidth - cardWidth) / 2 > 24
                  ? AppSpacing.md
                  : AppSpacing.lg,
              vertical: AppSpacing.lg,
            ),
            itemCount: moods.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
            itemBuilder: (context, i) {
              final mood = moods[i];
              return _MoodCard(
                mood: mood,
                selected: mood == selected,
                width: cardWidth,
                height: cardHeight,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onChanged(mood);
                  Scrollable.ensureVisible(
                    context,
                    alignment: 0.5,
                    duration: AppMotion.calm,
                    curve: AppMotion.curve,
                  );
                },
              );
            },
          ),
        );
      },
    );
  }
}

class _MoodCard extends StatelessWidget {
  const _MoodCard({
    required this.mood,
    required this.selected,
    required this.width,
    required this.height,
    required this.onTap,
  });

  final Mood mood;
  final bool selected;
  final double width;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = theme.brightness;
    final dark = b == Brightness.dark;
    final m = MoodTheme.forMood(mood);
    final accent = m.accentFor(b);
    final surface = dark
        ? theme.colorScheme.surfaceContainerHigh
        : theme.colorScheme.surfaceContainerLowest;

    return Semantics(
      selected: selected,
      child: Pressable(
        onTap: onTap,
        semanticLabel: mood.label,
        child: AnimatedScale(
          scale: selected ? 1.12 : 1,
          duration: AppMotion.calm,
          curve: Curves.easeOutBack,
          child: AnimatedContainer(
            duration: AppMotion.calm,
            curve: AppMotion.curve,
            width: width,
            height: height,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.hero),
              gradient: selected ? m.palette(b).cardGradient : null,
              color: selected ? null : surface,
              border: Border.all(
                color: selected ? accent : m.palette(b).border,
                width: selected ? 2 : 1,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: accent.withValues(alpha: dark ? 0.28 : 0.36),
                        blurRadius: 32,
                        offset: const Offset(0, 12),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedContainer(
                  duration: AppMotion.calm,
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected
                        ? accent
                        : accent.withValues(alpha: dark ? 0.16 : 0.14),
                  ),
                  child: Icon(
                    m.icon,
                    size: 24,
                    color: selected ? m.onAccent(b) : m.ink(b),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    mood.label,
                    maxLines: 1,
                    style: theme.textTheme.titleLarge,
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
