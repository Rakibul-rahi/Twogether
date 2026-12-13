import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/mood_selector.dart';
import '../../profile/application/profile_providers.dart';
import '../application/mood_providers.dart';
import '../domain/mood.dart';

/// "How are you feeling?": pick a mood and it is saved at once and shown to your partner.
/// TODO(ui-screens): superseded by the full-screen Set Mood screen.
Future<void> showMoodPicker(BuildContext context, WidgetRef ref) {
  final current = ref.read(myMoodProvider);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(top: AppSpacing.xs, bottom: AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('How are you feeling?', style: Theme.of(sheetContext).textTheme.headlineSmall),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    'Your partner sees it right away. It fades after a day.',
                    style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(color: Theme.of(sheetContext).colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            MoodSelector(selected: current, onChanged: (m) => _choose(context, sheetContext, ref, m)),
            if (current != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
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
  Navigator.of(sheetContext).pop();
  if (!context.mounted) return;
  final ok = await guarded(
    context, // the screen under the sheet: the sheet itself is gone by now
    () => ref.read(userRepositoryProvider).setMood(uid, mood?.key),
    action: 'save your mood',
  );
  if (ok && mood != null) ref.read(analyticsProvider).moodSet();
}
