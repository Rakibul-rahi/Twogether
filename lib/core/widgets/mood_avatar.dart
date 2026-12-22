import 'package:material_ui/material_ui.dart';

import '../../features/mood/domain/mood.dart';
import '../theme/app_theme.dart';
import '../theme/mood_theme.dart';
import 'soft_avatar.dart';

/// A person with *their own* mood on them: a ring in their mood's colour and its icon on a small badge. The ring
/// never follows the app's colour, so two of these side by side always say whose mood is whose.
class MoodAvatar extends StatelessWidget {
  const MoodAvatar({
    super.key,
    required this.name,
    required this.mood,
    this.imageUrl,
    this.size = 44,
    this.showGlow = false,
    this.breathing = false,
  });

  final String name;

  /// This person's mood. Null: a plain avatar without ring and badge.
  final Mood? mood;
  final String? imageUrl;

  /// Of the photo; the ring is drawn around it.
  final double size;
  final bool showGlow;
  final bool breathing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = theme.brightness;
    final m = MoodTheme.forMood(mood);
    final has = mood != null;
    final stroke = size >= 60 ? 3.0 : 2.0;
    final badge = (size * 0.4).clamp(17.0, 28.0);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedContainer(
          duration: AppMotion.mood,
          curve: AppMotion.curve,
          padding: EdgeInsets.all(stroke * 2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: m.accentFor(b).withValues(alpha: has ? 1 : 0),
              width: stroke,
            ),
          ),
          child: Theme(
            data: has ? AppTheme.forMood(mood, b) : theme,
            child: SoftAvatar(
              name: name,
              imageUrl: imageUrl,
              size: size,
              glowColor: m.glow(b),
              // The only glow belongs to a person's mood: none while they haven't shared one.
              showGlow: showGlow && has,
              breathing: breathing,
            ),
          ),
        ),
        Positioned(
          right: -1,
          bottom: -1,
          child: AnimatedScale(
            scale: has ? 1 : 0,
            duration: AppMotion.mood,
            curve: AppMotion.curve,
            child: AnimatedContainer(
              duration: AppMotion.mood,
              curve: AppMotion.curve,
              width: badge,
              height: badge,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: m.accentFor(b),
                border: Border.all(
                  color: theme.colorScheme.surfaceContainerHigh,
                  width: 1.5,
                ),
              ),
              child: has
                  ? ExcludeSemantics(
                      child: Icon(
                        m.icon,
                        size: badge * 0.5,
                        color: m.onAccent(b),
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ],
    );
  }
}
