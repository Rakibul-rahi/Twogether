import 'package:material_ui/material_ui.dart';

import '../../features/mood/domain/mood.dart';
import '../theme/app_theme.dart';
import '../theme/mood_theme.dart';
import 'pressable.dart';

/// A small pill showing a mood: its icon on a soft tint and its name. Use [label] to prefix who
/// it belongs to ("You · Calm"). With no mood it invites the person to set one.
class MoodChip extends StatelessWidget {
  const MoodChip({super.key, required this.mood, this.label, this.onTap, this.compact = false});

  final Mood? mood;

  /// Replaces the mood's name, e.g. "You · Calm".
  final String? label;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = theme.brightness;
    final m = MoodTheme.forMood(mood);
    final accent = m.accentFor(b);
    final text = label ?? (mood == null ? 'Set your mood' : mood!.label);

    return Pressable(
      onTap: onTap,
      semanticLabel: text,
      child: AnimatedContainer(
        duration: AppMotion.calm,
        curve: AppMotion.curve,
        padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14, vertical: compact ? 6 : 9),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: b == Brightness.dark ? 0.22 : 0.14),
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSwitcher(
              duration: AppMotion.calm,
              child: Icon(mood == null ? Icons.add_reaction_outlined : m.icon, key: ValueKey(mood), size: compact ? 16 : 18, color: m.ink(b)),
            ),
            SizedBox(width: compact ? 6 : 8),
            Flexible(
              child: AnimatedSwitcher(
                duration: AppMotion.calm,
                child: Text(
                  text,
                  key: ValueKey(text),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurface),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
