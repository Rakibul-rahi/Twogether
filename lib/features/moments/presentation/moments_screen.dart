import '../../../core/widgets/network_photo.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/access_gate.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/premium_card.dart';
import '../../../core/widgets/screen_body.dart';
import '../../../core/widgets/soft_avatar.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../../profile/domain/app_user.dart';
import '../application/moments_providers.dart';
import '../domain/moment.dart';
import '../domain/moments_feed.dart';
import '../../../core/widgets/adaptive.dart';
import 'add_moment.dart';

const _reactionEmojis = ['❤️', '😍', '😂', '🥺', '🔥', '🤗'];

/// The Moments tab: one shared feed of what is happening in both your lives, newest first, by day.
class MomentsScreen extends ConsumerWidget {
  const MomentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(accessProvider) != Access.paired) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Moments'),
          // A main tab: the big serif title of the design.
          titleTextStyle: Theme.of(context).textTheme.headlineMedium,
        ),
        body: const LockedFeature(
          icon: Icons.view_agenda_outlined,
          title: 'Your days, side by side',
          description:
              'Share photos and short videos through the day. Yours and theirs land in one feed, '
              'and you can react to every moment.',
        ),
      );
    }

    final feed = ref.watch(momentsFeedProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Moments'),
        // A main tab: the big serif title of the design.
        titleTextStyle: Theme.of(context).textTheme.headlineMedium,
      ),
      // Empty: the page itself has the button.
      floatingActionButton: feed.value?.isEmpty ?? false
          ? null
          : FloatingActionButton.extended(
              onPressed: () => addMoment(context, ref),
              icon: const Icon(Icons.add_a_photo),
              label: const Text('Moment'),
            ),
      // Loading more keeps the list on screen (the feed reloads under it).
      body: feed.hasValue
          ? _Feed(moments: feed.requireValue)
          : AsyncValueView(
              value: feed,
              onRetry: () => ref.invalidate(momentsFeedProvider),
              data: (_) => const SizedBox.shrink(),
            ),
    );
  }
}

class _Feed extends ConsumerWidget {
  const _Feed({required this.moments});

  final List<Moment> moments;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (moments.isEmpty) {
      return EmptyState(
        icon: Icons.photo_library_outlined,
        title: 'No moments yet',
        text: 'Share a photo from your day. It shows up here for both of you.',
        actionLabel: 'Share a moment',
        onAction: () => addMoment(context, ref),
      );
    }
    final theme = Theme.of(context);
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final uid = ref.watch(currentUidProvider);
    final me = ref.watch(currentUserProfileProvider).value;
    final partner = ref.watch(partnerProfileProvider).value;
    final limit = ref.watch(momentsLimitProvider);
    return ScreenBody(
      padding: const EdgeInsets.only(top: AppSpacing.xs, bottom: 96),
      children: [
        for (final day in groupByDay(moments, now)) ...[
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.sm,
              bottom: AppSpacing.xs,
            ),
            child: Semantics(
              header: true,
              child: Text(
                dayLabel(day.day, now).toUpperCase(),
                style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.4),
              ),
            ),
          ),
          for (final m in day.moments)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: _MomentCard(
                moment: m,
                mine: m.authorId == uid,
                author: m.authorId == uid ? me : partner,
                myReaction: uid == null ? null : m.reactions[uid],
              ),
            ),
        ],
        // A full page means there may be older ones.
        if (moments.length >= limit)
          Center(
            child: TextButton(
              onPressed: ref.read(momentsLimitProvider.notifier).more,
              child: const Text('Show earlier moments'),
            ),
          ),
      ],
    );
  }
}

class _MomentCard extends ConsumerWidget {
  const _MomentCard({
    required this.moment,
    required this.mine,
    required this.author,
    required this.myReaction,
  });

  final Moment moment;
  final bool mine;
  final AppUser? author;
  final String? myReaction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final name = mine ? 'You' : (author?.firstName ?? 'Your partner');
    final time = formatMinutes(moment.localMinutes);
    final reactions = moment.reactions.values.join(' ');
    return PremiumCard(
      padding: EdgeInsets.zero,
      semanticLabel:
          '$name, $time${moment.caption == null ? '' : ': ${moment.caption}'}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  SoftAvatar(
                    name: author?.displayName ?? '',
                    imageUrl: author?.photoUrl,
                    size: 32,
                    showGlow: false,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    // The time goes under a name that needs the whole line.
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.xs,
                      children: [
                        Text(name, style: theme.textTheme.titleSmall),
                        Text(
                          mine ? time : '$time their time',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            AspectRatio(
              // A phone on its side is lower than the tall picture would be.
              aspectRatio: isShortLandscape(context) ? 16 / 9 : 4 / 5,
              child: moment.type == MomentType.photo
                  ? NetworkPhoto(url: moment.mediaUrl, fitWidth: 1280)
                  // TODO: add video_player for in-app playback.
                  : ColoredBox(
                      // A shade off the card, so the frame shows on a white card too.
                      color: Color.alphaBlend(
                        theme.colorScheme.onSurface.withValues(alpha: 0.06),
                        theme.colorScheme.surfaceContainerHighest,
                      ),
                      child: const Center(
                        child: Icon(Icons.play_circle_outline, size: 48),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (moment.caption != null)
                    Text(moment.caption!, style: theme.textTheme.bodyLarge),
                  Row(
                    children: [
                      Expanded(
                        child: reactions.isEmpty
                            ? Text(
                                mine ? 'No reactions yet' : '',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: muted,
                                ),
                              )
                            : Text(
                                reactions,
                                style: theme.textTheme.titleMedium,
                              ),
                      ),
                      if (!mine)
                        TextButton.icon(
                          onPressed: () => _pickReaction(context, ref),
                          icon: Text(myReaction ?? '🤍'),
                          label: Text(myReaction == null ? 'React' : 'Change'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickReaction(BuildContext context, WidgetRef ref) async {
    final emoji = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (final e in _reactionEmojis)
                IconButton(
                  tooltip: e == myReaction ? 'Remove $e' : 'React $e',
                  onPressed: () => Navigator.pop(context, e),
                  icon: Text(e, style: const TextStyle(fontSize: 32)),
                ),
            ],
          ),
        ),
      ),
    );
    final coupleId = ref.read(currentCoupleIdProvider);
    final uid = ref.read(currentUidProvider);
    if (emoji == null || coupleId == null || uid == null) return;
    if (!context.mounted) return;
    await guarded(
      context,
      // Tapping the one you already chose takes it back.
      () => ref
          .read(momentsRepositoryProvider)
          .react(coupleId, moment.id, uid, emoji == myReaction ? null : emoji),
      action: 'send your reaction',
    );
  }
}
