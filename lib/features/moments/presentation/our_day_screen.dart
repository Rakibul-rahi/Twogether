import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/friendly_error.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/access_gate.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../application/moments_providers.dart';
import '../domain/moment.dart';
import 'add_moment.dart';

const _reactionEmojis = ['❤️', '😍', '😂', '🥺', '🔥', '🤗'];

/// Two columns, my day and your day, lined up by each person's local time.
class OurDayScreen extends ConsumerWidget {
  const OurDayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = ref.watch(selectedDayProvider);
    final uid = ref.watch(currentUidProvider);
    final me = ref.watch(currentUserProfileProvider).value;
    final partner = ref.watch(partnerProfileProvider).value;
    final isToday = day == localDateKey();

    if (ref.watch(accessProvider) != Access.paired) {
      return Scaffold(
        appBar: AppBar(title: const Text('Moments')),
        body: const LockedFeature(
          icon: Icons.view_agenda_outlined,
          title: 'Your days, side by side',
          description: 'Share photos and short videos through the day. Yours and theirs line up by each person\'s local time, '
              'and you can react to every moment.',
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isToday ? 'Moments' : DateFormat.MMMEd().format(DateTime.parse(day))),
        actions: [
          IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => ref.read(selectedDayProvider.notifier).shift(-1)),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: isToday ? null : () => ref.read(selectedDayProvider.notifier).shift(1),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => addMoment(context, ref),
        icon: const Icon(Icons.add_a_photo),
        label: const Text('Moment'),
      ),
      body: AsyncValueView(
        value: ref.watch(dayMomentsProvider),
        onRetry: () => ref.invalidate(dayMomentsProvider),
        data: (moments) {
          final mine = moments.where((m) => m.authorId == uid).toList();
          final theirs = moments.where((m) => m.authorId != uid).toList();
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _Column(title: me?.firstName ?? 'Me', moments: mine, canReact: false)),
              const VerticalDivider(width: 1),
              Expanded(child: _Column(title: partner?.firstName ?? 'Partner', moments: theirs, canReact: true)),
            ],
          );
        },
      ),
    );
  }
}

class _Column extends StatelessWidget {
  const _Column({required this.title, required this.moments, required this.canReact});

  final String title;
  final List<Moment> moments;
  final bool canReact;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(title, style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
        ),
        if (moments.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('No moments yet', textAlign: TextAlign.center),
          ),
        for (final m in moments) _MomentCard(moment: m, canReact: canReact),
      ],
    );
  }
}

class _MomentCard extends ConsumerWidget {
  const _MomentCard({required this.moment, required this.canReact});

  final Moment moment;
  final bool canReact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onLongPress: canReact ? () => _pickReaction(context, ref) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 3 / 4,
              child: moment.type == MomentType.photo
                  ? CachedNetworkImage(imageUrl: moment.mediaUrl, fit: BoxFit.cover)
                  // TODO: add video_player for in-app playback.
                  : ColoredBox(
                      color: theme.colorScheme.surfaceContainerHighest,
                      child: const Center(child: Icon(Icons.play_circle_outline, size: 48)),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(formatMinutes(moment.localMinutes), style: theme.textTheme.labelSmall),
                  if (moment.caption != null) Text(moment.caption!),
                  if (moment.reactions.isNotEmpty) Text(moment.reactions.values.join(' ')),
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
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (final e in _reactionEmojis)
                IconButton(onPressed: () => Navigator.pop(context, e), icon: Text(e, style: const TextStyle(fontSize: 32))),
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
      () => ref.read(momentsRepositoryProvider).react(coupleId, moment.id, uid, emoji),
      action: 'send your reaction',
    );
  }
}
