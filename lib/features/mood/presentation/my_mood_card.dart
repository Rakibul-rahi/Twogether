import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/mood_theme.dart';
import '../../../core/widgets/mood_avatar.dart';
import '../../../core/widgets/premium_card.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../application/mood_providers.dart';
import 'mood_picker.dart';

/// How *I* feel, in my own mood's colour (the app around it wears my partner's). Tap to change it.
class MyMoodCard extends ConsumerWidget {
  const MyMoodCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = Theme.of(context);
    final b = app.brightness;
    final mood = ref.watch(myMoodProvider);
    // My mood's own theme, not a tint over my partner's: the two colours never mix.
    final theme = mood == null ? app : AppTheme.forMood(mood, b);
    final m = MoodTheme.forMood(mood);
    final me = ref.watch(currentUserProfileProvider).value;
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    final title = mood == null ? 'Set your mood' : 'You · ${mood.label}';
    final text = mood == null
        ? 'It colours the app for $partner.'
        : 'This is the colour $partner sees. Tap to change.';

    return Theme(
      data: theme,
      child: PremiumCard(
        onTap: () => showMoodPicker(context, ref),
        tint: mood == null ? null : m.wash(b),
        cornerWash: true,
        padding: const EdgeInsets.all(AppSpacing.md),
        semanticLabel: '$title. $text',
        child: Row(
          children: [
            MoodAvatar(
              name: me?.displayName ?? '',
              imageUrl: me?.photoUrl,
              mood: mood,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedSwitcher(
                    duration: AppMotion.mood,
                    layoutBuilder: (current, previous) => Stack(
                      alignment: Alignment.centerLeft,
                      children: [...previous, ?current],
                    ),
                    child: Text(
                      title,
                      key: ValueKey(mood),
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  Text(text, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Icon(
              mood == null ? Icons.add_reaction_outlined : Icons.edit_rounded,
              size: 20,
              color: theme.colorScheme.primary,
            ),
          ],
        ),
      ),
    );
  }
}
