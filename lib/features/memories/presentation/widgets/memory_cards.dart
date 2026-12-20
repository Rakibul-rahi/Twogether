import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/access_gate.dart';
import '../../../../core/widgets/network_photo.dart';
import '../../../../core/widgets/premium_card.dart';
import '../../../album/application/album_providers.dart';
import '../../../couple/application/couple_providers.dart';
import '../../../timeline/application/timeline_providers.dart';
import '../../../timeline/presentation/timeline_screen.dart';

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: Theme.of(context).textTheme.labelSmall?.copyWith(letterSpacing: 1.4),
  );
}

/// Preview of the shared albums: the newest covers, opens the full list.
class AlbumsCard extends ConsumerWidget {
  const AlbumsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final albums = ref.watch(albumsProvider).value ?? const [];
    return PremiumCard(
      delay: const Duration(milliseconds: 80),
      onTap: () {
        if (ensurePaired(context, ref)) context.push(Routes.albums);
      },
      semanticLabel: 'Photo Albums',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: _Eyebrow('Photo Albums')),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text('Our photos', style: theme.textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            albums.isEmpty
                ? 'Create an album for your trips, dates and everyday days.'
                : '${albums.length} ${albums.length == 1 ? 'album' : 'albums'} shared between you',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (albums.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                for (final a in albums.take(3))
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.xs),
                      child: _CoverThumb(albumId: a.id),
                    ),
                  ),
                for (var i = albums.take(3).length; i < 3; i++)
                  const Expanded(child: SizedBox()),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CoverThumb extends ConsumerWidget {
  const _CoverThumb({required this.albumId});

  final String albumId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cover = ref.watch(albumCoverProvider(albumId)).value;
    final tint = Theme.of(context).colorScheme.primary.withValues(alpha: 0.12);
    return AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.input),
        child: cover == null
            ? ColoredBox(
                color: tint,
                child: Icon(
                  Icons.photo_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
              )
            : NetworkPhoto(url: cover.mediaUrl, square: 260),
      ),
    );
  }
}

/// Preview of the relationship timeline: the most recent entries, opens the full story.
class TimelineCard extends ConsumerWidget {
  const TimelineCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final couple = ref.watch(currentCoupleProvider).value;
    final milestones = ref.watch(milestonesProvider).value ?? const [];
    final entries = buildTimeline(
      milestones: milestones,
      relationshipStart: couple?.relationshipStart,
      nextVisitAt: couple?.nextVisitAt,
      now: DateTime.now(),
    );
    return PremiumCard(
      delay: const Duration(milliseconds: 160),
      onTap: () {
        if (ensurePaired(context, ref)) context.push(Routes.timeline);
      },
      semanticLabel: 'Our Timeline',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: _Eyebrow('Our Timeline')),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text('Our story', style: theme.textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          if (entries.isEmpty)
            Text(
              'Add your first milestone: a first date, a visit, an anniversary.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else
            for (final e in entries.take(3))
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: e.kind == EntryKind.upcoming
                            ? Colors.transparent
                            : theme.colorScheme.primary,
                        border: e.kind == EntryKind.upcoming
                            ? Border.all(
                                color: theme.colorScheme.primary,
                                width: 1.5,
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      // The date goes under a title that needs the whole line.
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpacing.sm,
                        children: [
                          Text(
                            e.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall,
                          ),
                          Text(
                            DateFormat.yMMMd().format(e.date),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

/// Entry to the couple quizzes: says how many are waiting for you.
