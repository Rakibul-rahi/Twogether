import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/network_photo.dart';
import '../../../core/widgets/premium_card.dart';
import '../../../core/widgets/screen_body.dart';
import '../../couple/application/couple_providers.dart';
import '../application/timeline_providers.dart';
import '../domain/milestone.dart';
import 'milestone_editor.dart';

enum EntryKind { upcoming, milestone, start }

/// One row of the timeline: a milestone, the "together since" start, or the next visit.
class TimelineEntry {
  const TimelineEntry({required this.kind, required this.date, required this.title, this.note, this.photoUrl, this.milestone});

  final EntryKind kind;
  final DateTime date;
  final String title;
  final String? note;
  final String? photoUrl;
  final Milestone? milestone;
}

/// Next visit first (if still ahead), then everything else newest to oldest, including the
/// couple's start date as the natural first entry of their story.
List<TimelineEntry> buildTimeline({required List<Milestone> milestones, DateTime? relationshipStart, DateTime? nextVisitAt, required DateTime now}) {
  final past = <TimelineEntry>[
    for (final m in milestones)
      if (m.date != null) TimelineEntry(kind: EntryKind.milestone, date: m.date!, title: m.title, note: m.note, photoUrl: m.photoUrl, milestone: m),
    if (relationshipStart != null) TimelineEntry(kind: EntryKind.start, date: relationshipStart, title: 'We became a couple'),
  ]..sort((a, b) => b.date.compareTo(a.date));
  return [
    if (nextVisitAt != null && nextVisitAt.isAfter(now)) TimelineEntry(kind: EntryKind.upcoming, date: nextVisitAt, title: 'Next time together'),
    ...past,
  ];
}

class TimelineScreen extends ConsumerWidget {
  const TimelineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final milestones = ref.watch(milestonesProvider);
    final couple = ref.watch(currentCoupleProvider).value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Our timeline'),
        actions: [IconButton(tooltip: 'Add a milestone', onPressed: () => showMilestoneEditor(context), icon: const Icon(Icons.add_rounded))],
      ),
      body: AsyncValueView<List<Milestone>>(
        value: milestones,
        onRetry: () => ref.invalidate(milestonesProvider),
        data: (list) {
          final entries = buildTimeline(
            milestones: list,
            relationshipStart: couple?.relationshipStart,
            nextVisitAt: couple?.nextVisitAt,
            now: DateTime.now(),
          );
          if (entries.isEmpty) {
            return EmptyState(
              icon: Icons.timeline_rounded,
              title: 'Your story starts here',
              text: 'Add the moments that matter: your first date, a visit, an anniversary.',
              actionLabel: 'Add a milestone',
              onAction: () => showMilestoneEditor(context),
            );
          }
          return ScreenBody(children: [
            for (var i = 0; i < entries.length; i++) ...[
              if (_header(entries, i) case final h?) _YearHeader(year: h),
              _EntryRow(entry: entries[i], first: i == 0, last: i == entries.length - 1),
            ],
          ]);
        },
      ),
    );
  }
}

/// The heading that starts a new group: "Coming up" for the next visit, then one per year.
String? _header(List<TimelineEntry> entries, int i) {
  final e = entries[i];
  if (e.kind == EntryKind.upcoming) return 'Coming up';
  if (i == 0 || entries[i - 1].kind == EntryKind.upcoming || entries[i - 1].date.year != e.date.year) return '${e.date.year}';
  return null;
}

class _YearHeader extends StatelessWidget {
  const _YearHeader({required this.year});

  final String year;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs, left: 44),
        child: Text(year, style: Theme.of(context).textTheme.headlineMedium),
      );
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry, required this.first, required this.last});

  final TimelineEntry entry;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final line = theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.25);
    final upcoming = entry.kind == EntryKind.upcoming;
    final milestone = entry.milestone;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 32,
            child: Column(children: [
              Container(width: 2, height: 22, color: first ? Colors.transparent : line),
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: upcoming ? Colors.transparent : accent,
                  border: upcoming ? Border.all(color: accent, width: 2) : null,
                  boxShadow: upcoming ? null : [BoxShadow(color: accent.withValues(alpha: 0.35), blurRadius: 10)],
                ),
                child: entry.kind == EntryKind.start ? Icon(Icons.favorite_rounded, size: 10, color: theme.colorScheme.onPrimary) : null,
              ),
              Expanded(child: Container(width: 2, color: last ? Colors.transparent : line)),
            ]),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: PremiumCard(
                onTap: milestone == null ? null : () => showMilestoneEditor(context, existing: milestone),
                semanticLabel: entry.title,
                padding: EdgeInsets.zero,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (entry.photoUrl != null) AspectRatio(aspectRatio: 16 / 10, child: NetworkPhoto(url: entry.photoUrl!, square: 700)),
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(DateFormat.yMMMMd().format(entry.date).toUpperCase(), style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.2)),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(entry.title, style: theme.textTheme.titleLarge),
                            if ((entry.note ?? '').isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Text(entry.note!, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
