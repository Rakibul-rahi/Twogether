import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/analytics/analytics.dart';
import '../../../../core/errors/friendly_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../mood/application/mood_providers.dart';
import '../../../mood/domain/mood.dart';
import '../../../profile/application/profile_providers.dart';

/// After a perfect match: offers to set your mood to Loved (never sets it for you), then confirms once it is.
class MoodNudge extends ConsumerStatefulWidget {
  const MoodNudge({super.key});

  @override
  ConsumerState<MoodNudge> createState() => _MoodNudgeState();
}

class _MoodNudgeState extends ConsumerState<MoodNudge> {
  bool _busy = false;

  Future<void> _set() async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    setState(() => _busy = true);
    final ok = await guarded(
      context,
      () => ref.read(userRepositoryProvider).setMood(uid, Mood.loved.key),
      action: 'set your mood',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) ref.read(analyticsProvider).moodSet();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (ref.watch(myMoodProvider) == Mood.loved) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.favorite_rounded,
            size: 18,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: AppSpacing.xs),
          Text('Your mood is Loved', style: theme.textTheme.labelLarge),
        ],
      );
    }
    return GradientButton(
      label: 'Set your mood to Loved?',
      icon: Icons.favorite_rounded,
      tonal: true,
      loading: _busy,
      onPressed: _set,
    );
  }
}
