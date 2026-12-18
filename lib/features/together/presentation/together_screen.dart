import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/access_gate.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/network_photo.dart';
import '../../../core/widgets/premium_card.dart';
import '../../../core/widgets/screen_body.dart';
import '../../album/application/album_providers.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../../timeline/application/timeline_providers.dart';
import '../../timeline/presentation/timeline_screen.dart';
import '../../bucket/presentation/widgets/bucket_entry_card.dart';
import '../../play/presentation/widgets/play_entry_card.dart';
import '../../wrapped/presentation/widgets/wrapped_entry_card.dart';
import '../../quiz/application/quiz_providers.dart';
import '../application/together_providers.dart';

class TogetherScreen extends ConsumerWidget {
  const TogetherScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Together')),
      body: ScreenBody(
        children: [
          const _DailyQuestionCard(),
          const SizedBox(height: AppSpacing.md),
          const _AlbumsCard(),
          const SizedBox(height: AppSpacing.md),
          const _TimelineCard(),
          const SizedBox(height: AppSpacing.md),
          const _QuizzesCard(),
          const SizedBox(height: AppSpacing.md),
          const PlayEntryCard(delay: Duration(milliseconds: 300)),
          const SizedBox(height: AppSpacing.md),
          const BucketEntryCard(delay: Duration(milliseconds: 360)),
          const SizedBox(height: AppSpacing.md),
          const WrappedEntryCard(delay: Duration(milliseconds: 420)),
          const SizedBox(height: AppSpacing.md),
          const _SoonRow(icon: Icons.flight_takeoff_rounded, title: 'Plan our next visit'),
        ],
      ),
    );
  }
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: Theme.of(context).textTheme.labelSmall?.copyWith(letterSpacing: 1.4));
}

/// Preview of the shared albums: the newest covers, opens the full list.
class _AlbumsCard extends ConsumerWidget {
  const _AlbumsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final albums = ref.watch(albumsProvider).value ?? const [];
    return PremiumCard(
      delay: const Duration(milliseconds: 80),
      onTap: () {
        if (ensurePaired(context, ref)) context.push(Routes.albums);
      },
      semanticLabel: 'Our albums',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(child: _Eyebrow('Albums')),
            Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
          ]),
          const SizedBox(height: AppSpacing.xs),
          Text('Our photos', style: theme.textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            albums.isEmpty ? 'Create an album for your trips, dates and everyday days.' : '${albums.length} ${albums.length == 1 ? 'album' : 'albums'} shared between you',
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          if (albums.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Row(children: [
              for (final a in albums.take(3)) Expanded(child: Padding(padding: const EdgeInsets.only(right: AppSpacing.xs), child: _CoverThumb(albumId: a.id))),
              for (var i = albums.take(3).length; i < 3; i++) const Expanded(child: SizedBox()),
            ]),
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
        child: cover == null ? ColoredBox(color: tint, child: Icon(Icons.photo_outlined, color: Theme.of(context).colorScheme.primary)) : NetworkPhoto(url: cover.mediaUrl, square: 260),
      ),
    );
  }
}

/// Preview of the relationship timeline: the most recent entries, opens the full story.
class _TimelineCard extends ConsumerWidget {
  const _TimelineCard();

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
      semanticLabel: 'Our timeline',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(child: _Eyebrow('Timeline')),
            Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
          ]),
          const SizedBox(height: AppSpacing.xs),
          Text('Our story', style: theme.textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          if (entries.isEmpty)
            Text('Add your first milestone: a first date, a visit, an anniversary.', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant))
          else
            for (final e in entries.take(3))
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Row(children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: e.kind == EntryKind.upcoming ? Colors.transparent : theme.colorScheme.primary,
                      border: e.kind == EntryKind.upcoming ? Border.all(color: theme.colorScheme.primary, width: 1.5) : null,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall)),
                  Text(DateFormat.yMMMd().format(e.date), style: theme.textTheme.bodySmall),
                ]),
              ),
        ],
      ),
    );
  }
}

/// Entry to the couple quizzes: says how many are waiting for you.
class _QuizzesCard extends ConsumerWidget {
  const _QuizzesCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final waiting = ref.watch(quizHubSessionsProvider).forMe.length;
    return PremiumCard(
      delay: const Duration(milliseconds: 240),
      onTap: () {
        if (ensurePaired(context, ref)) context.push(Routes.quizzes);
      },
      semanticLabel: waiting == 0 ? 'Couple quizzes' : 'Couple quizzes, $waiting waiting for you',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(child: _Eyebrow('Quizzes')),
            Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
          ]),
          const SizedBox(height: AppSpacing.xs),
          Text('How alike are you?', style: theme.textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            waiting == 0 ? 'Answer on your own, then see your answers side by side.' : '$waiting waiting for you',
            style: theme.textTheme.bodyMedium?.copyWith(color: waiting == 0 ? theme.colorScheme.onSurfaceVariant : theme.colorScheme.primary),
          ),
        ],
      ),
    );
  }
}

class _SoonRow extends StatelessWidget {
  const _SoonRow({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xs),
      child: Row(children: [
        Icon(icon, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(title, style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
        Text('Coming soon', style: theme.textTheme.bodySmall),
      ]),
    );
  }
}

class _DailyQuestionCard extends ConsumerStatefulWidget {
  const _DailyQuestionCard();

  @override
  ConsumerState<_DailyQuestionCard> createState() => _DailyQuestionCardState();
}

class _DailyQuestionCardState extends ConsumerState<_DailyQuestionCard> {
  final _answer = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final coupleId = ref.read(currentCoupleIdProvider);
    final uid = ref.read(currentUidProvider);
    if (coupleId == null || uid == null || _answer.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      await ref.read(questionsRepositoryProvider).submitAnswer(
            coupleId: coupleId,
            dateKey: ref.read(todayKeyProvider),
            questionText: ref.read(todayQuestionProvider).value?.text ?? ref.read(todayQuestionTextProvider),
            uid: uid,
            text: _answer.text.trim(),
          );
      ref.read(analyticsProvider).answerSubmitted();
    } catch (e, st) {
      logHandledError(e, st);
      if (mounted) showSnack(context, friendlyError(e, action: 'send your answer'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final question = ref.watch(todayQuestionProvider).value;
    final String questionText = question?.text ?? ref.watch(todayQuestionTextProvider);
    final mine = ref.watch(myAnswerProvider).value;
    final theirs = ref.watch(partnerAnswerProvider).value;
    final partner = ref.watch(partnerProfileProvider).value;
    final partnerId = ref.watch(partnerIdProvider);
    final partnerAnswered = partnerId != null && (question?.answeredBy.contains(partnerId) ?? false);

    return PremiumCard(
      hero: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Eyebrow('Today\'s question'),
          const SizedBox(height: AppSpacing.xs),
          Text(questionText, style: theme.textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.md),
          if (ref.watch(accessProvider) != Access.paired) ...[
            Text('Answer together: your answers stay hidden until you have both replied.', style: theme.textTheme.bodyMedium?.copyWith(color: muted)),
            const SizedBox(height: AppSpacing.sm),
            const AccessActions(),
          ] else if (mine == null) ...[
            if (partnerAnswered)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Text('${partner?.firstName ?? 'Your partner'} answered. Your turn.', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.primary)),
              ),
            TextField(
              controller: _answer,
              minLines: 2,
              maxLines: 5,
              maxLength: 2000,
              decoration: const InputDecoration(hintText: 'Your answer stays hidden until you both answer'),
            ),
            const SizedBox(height: AppSpacing.xs),
            GradientButton(label: 'Answer', loading: _busy, onPressed: _submit),
          ] else ...[
            _AnswerBubble(label: 'You', text: mine.text),
            const SizedBox(height: AppSpacing.xs),
            if (question?.revealed == true && theirs != null)
              _AnswerBubble(label: partner?.firstName ?? 'Partner', text: theirs.text)
            else
              Row(children: [
                Icon(Icons.lock_outline_rounded, size: 16, color: muted),
                const SizedBox(width: AppSpacing.xs),
                Expanded(child: Text('Waiting for ${partner?.firstName ?? 'your partner'} to answer', style: theme.textTheme.bodyMedium?.copyWith(color: muted))),
              ]),
          ],
        ],
      ),
    );
  }
}

class _AnswerBubble extends StatelessWidget {
  const _AnswerBubble({required this.label, required this.text});

  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: theme.colorScheme.primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(AppRadius.input)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.2)),
          const SizedBox(height: 2),
          Text(text, style: theme.textTheme.bodyLarge),
        ],
      ),
    );
  }
}
