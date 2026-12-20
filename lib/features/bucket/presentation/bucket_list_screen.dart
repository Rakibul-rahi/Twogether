import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/network_photo.dart';
import '../../../core/widgets/premium_card.dart';
import '../../../core/widgets/screen_body.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../application/bucket_providers.dart';
import '../domain/bucket_item.dart';
import '../domain/bucket_logic.dart';
import 'bucket_editor.dart';
import 'widgets/bucket_icons.dart';

/// Things to do together: filter by kind, tick them off, add photos from your albums.
class BucketListScreen extends ConsumerStatefulWidget {
  const BucketListScreen({super.key});

  @override
  ConsumerState<BucketListScreen> createState() => _BucketListScreenState();
}

class _BucketListScreenState extends ConsumerState<BucketListScreen> {
  BucketCategory? _filter;

  Future<void> _toggle(BucketItem item) async {
    final coupleId = ref.read(currentCoupleIdProvider);
    final uid = ref.read(currentUidProvider);
    if (coupleId == null || uid == null) return;
    final done = !item.done;
    final ok = await guarded(
      context,
      () => ref
          .read(bucketRepositoryProvider)
          .setDone(coupleId, item.id, uid, done: done),
      action: done ? 'tick that off' : 'put that back',
    );
    if (ok && done) ref.read(analyticsProvider).bucketItemDone();
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(bucketItemsProvider);
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    final uid = ref.watch(currentUidProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Our bucket list'),
        actions: [
          IconButton(
            tooltip: 'Add something',
            onPressed: () => showBucketEditor(context),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: AsyncValueView<List<BucketItem>>(
        value: items,
        onRetry: () => ref.invalidate(bucketItemsProvider),
        data: (all) {
          if (all.isEmpty) {
            return EmptyState(
              icon: Icons.checklist_rounded,
              title: 'Your bucket list is empty',
              text:
                  'Add places to see, food to try, things to do and dreams to chase, together with $partner.',
              actionLabel: 'Add something',
              onAction: () => showBucketEditor(context),
            );
          }
          final view = bucketView(all, category: _filter);
          final progress = bucketProgress(all, category: _filter);
          final theme = Theme.of(context);
          return ScreenBody(
            children: [
              _FilterBar(
                selected: _filter,
                onSelected: (c) => setState(() => _filter = c),
              ),
              const SizedBox(height: AppSpacing.sm),
              _ProgressLine(progress: progress),
              const SizedBox(height: AppSpacing.md),
              if (view.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Text(
                    'Nothing under ${_filter?.label ?? 'this'} yet.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              if (view.todo.isNotEmpty) ...[
                const _Heading('To do'),
                for (final i in view.todo)
                  _ItemCard(
                    item: i,
                    byPartner: i.createdBy != uid,
                    partner: partner,
                    onToggle: () => _toggle(i),
                  ),
              ],
              if (view.done.isNotEmpty) ...[
                const _Heading('Done together'),
                for (final i in view.done)
                  _ItemCard(
                    item: i,
                    byPartner: i.createdBy != uid,
                    partner: partner,
                    onToggle: () => _toggle(i),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.selected, required this.onSelected});

  final BucketCategory? selected;
  final ValueChanged<BucketCategory?> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        Padding(
          padding: const EdgeInsets.only(right: AppSpacing.xs),
          child: ChoiceChip(
            label: const Text('All'),
            selected: selected == null,
            onSelected: (_) => onSelected(null),
          ),
        ),
        for (final c in BucketCategory.pickable)
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.xs),
            child: ChoiceChip(
              avatar: Icon(bucketIcon(c), size: 18),
              label: Text(c.label),
              selected: selected == c,
              onSelected: (_) => onSelected(selected == c ? null : c),
            ),
          ),
      ],
    ),
  );
}

class _ProgressLine extends StatelessWidget {
  const _ProgressLine({required this.progress});

  final BucketProgress progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = progress.total == 0
        ? 'Nothing here yet'
        : progress.left == 0
        ? 'All ${progress.total} done together'
        : '${progress.done} of ${progress.total} done together';
    return Semantics(
      label: text,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          LinearProgressIndicator(
            value: progress.fraction,
            borderRadius: BorderRadius.circular(8),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.xs, top: AppSpacing.xs),
    child: Semantics(
      header: true,
      child: Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(letterSpacing: 1.4),
      ),
    ),
  );
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.item,
    required this.byPartner,
    required this.partner,
    required this.onToggle,
  });

  final BucketItem item;
  final bool byPartner;
  final String partner;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final primary = theme.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: PremiumCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        onTap: () => showBucketEditor(context, existing: item),
        semanticLabel:
            '${item.title}, ${item.category.label}, ${item.done ? 'done' : 'to do'}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  button: true,
                  label: item.done ? 'Mark as not done' : 'Mark as done',
                  child: InkResponse(
                    onTap: onToggle,
                    radius: 28,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xxs),
                      child: Icon(
                        item.done
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 30,
                        color: item.done ? primary : muted,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          decoration: item.done
                              ? TextDecoration.lineThrough
                              : null,
                          color: item.done ? muted : null,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(
                            bucketIcon(item.category),
                            size: 14,
                            color: muted,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              byPartner
                                  ? '${item.category.label} · $partner added'
                                  : item.category.label,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: muted,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      if ((item.note ?? '').isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          item.note!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (item.photoUrls.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                height: 72,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: item.photoUrls.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppSpacing.xs),
                  itemBuilder: (_, i) => ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    child: SizedBox.square(
                      dimension: 72,
                      child: NetworkPhoto(url: item.photoUrls[i], square: 200),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
