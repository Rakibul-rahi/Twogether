import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/widgets/access_gate.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../application/mood_providers.dart';
import '../domain/mood.dart';

/// Home: how their partner feels, and the button to say how you feel.
class MoodCard extends ConsumerWidget {
  const MoodCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final partner = ref.watch(partnerProfileProvider).value;
    final theirs = ref.watch(partnerMoodProvider);
    final mine = ref.watch(myMoodProvider);
    final name = partner?.firstName ?? 'Your partner';

    return Card(
      color: theme.colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(theirs?.emoji ?? '💭', style: const TextStyle(fontSize: 40)),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(theirs == null ? '$name hasn\'t shared a mood' : '$name is feeling ${theirs.label.toLowerCase()}',
                          style: theme.textTheme.titleMedium),
                      Text(theirs == null
                          ? 'Their mood will colour your app when they do.'
                          : 'Their mood is colouring your app.'),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                if (ensurePaired(context, ref)) showMoodPicker(context, ref);
              },
              icon: Text(mine?.emoji ?? '🙂'),
              label: Text(mine == null ? 'Set my mood' : 'I feel ${mine.label.toLowerCase()} · change'),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showMoodPicker(BuildContext context, WidgetRef ref) {
  final current = ref.read(myMoodProvider);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('How are you feeling?', style: Theme.of(sheetContext).textTheme.titleLarge),
            const SizedBox(height: 4),
            const Text('Your partner sees it right away and the app takes on its colour. It fades after a day.'),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in Mood.values)
                  ChoiceChip(
                    selected: m == current,
                    avatar: Text(m.emoji),
                    label: Text(m.label),
                    onSelected: (_) => _choose(context, sheetContext, ref, m),
                  ),
              ],
            ),
            if (current != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: () => _choose(context, sheetContext, ref, null), child: const Text('Clear my mood')),
              ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _choose(BuildContext context, BuildContext sheetContext, WidgetRef ref, Mood? mood) async {
  final uid = ref.read(currentUidProvider);
  if (uid == null) return;
  HapticFeedback.selectionClick();
  Navigator.of(sheetContext).pop();
  if (!context.mounted) return;
  final ok = await guarded(
    context, // the screen under the sheet: the sheet itself is gone by now
    () => ref.read(userRepositoryProvider).setMood(uid, mood?.key),
    action: 'save your mood',
  );
  if (ok && mood != null) ref.read(analyticsProvider).moodSet();
}
