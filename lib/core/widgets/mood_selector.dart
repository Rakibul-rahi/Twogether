import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/mood/domain/mood.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/mood_theme.dart';
import 'pressable.dart';

/// A horizontal row of large mood cards. The chosen one grows and glows in its own colour; the
/// others stay quiet. Tapping selects with a soft haptic and centres the card.
class MoodSelector extends StatelessWidget {
  const MoodSelector({super.key, required this.selected, required this.onChanged, this.moods = Mood.values});

  final Mood? selected;
  final ValueChanged<Mood> onChanged;
  final List<Mood> moods;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final cardWidth = (box.maxWidth * 0.34).clamp(112.0, 156.0);
      final cardHeight = cardWidth * 1.3;
      return SizedBox(
        height: cardHeight * 1.12 + AppSpacing.xl,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          padding: EdgeInsets.symmetric(horizontal: (box.maxWidth - cardWidth) / 2 > 24 ? AppSpacing.md : AppSpacing.lg, vertical: AppSpacing.lg),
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
                Scrollable.ensureVisible(context, alignment: 0.5, duration: AppMotion.calm, curve: AppMotion.curve);
              },
            );
          },
        ),
      );
    });
  }
}

class _MoodCard extends StatelessWidget {
  const _MoodCard({required this.mood, required this.selected, required this.width, required this.height, required this.onTap});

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
    final surface = dark ? theme.colorScheme.surfaceContainerHigh : theme.colorScheme.surfaceContainerLowest;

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
              gradient: selected
                  ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: m.backgroundGradient(Brightness.light).colors)
                  : null,
              color: selected ? null : surface,
              boxShadow: selected
                  ? [BoxShadow(color: accent.withValues(alpha: dark ? 0.5 : 0.42), blurRadius: 32, offset: const Offset(0, 12))]
                  : AppShadows.soft(b),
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
                    color: selected ? Colors.white.withValues(alpha: 0.55) : accent.withValues(alpha: dark ? 0.22 : 0.14),
                  ),
                  child: Icon(m.icon, size: 24, color: m.ink(selected ? Brightness.light : b)),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    mood.label,
                    maxLines: 1,
                    style: theme.textTheme.titleLarge?.copyWith(
                      // On the pastel gradient the text must stay dark, in both modes.
                      color: selected ? AppColors.lightText : theme.colorScheme.onSurface,
                    ),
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
