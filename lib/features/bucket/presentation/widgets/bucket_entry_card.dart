import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/access_gate.dart';
import '../../../../core/widgets/premium_card.dart';
import '../../application/bucket_providers.dart';
import '../../domain/bucket_logic.dart';

/// The way into the bucket list, on the Together tab: how far along you are.
class BucketEntryCard extends ConsumerWidget {
  const BucketEntryCard({super.key, this.delay});

  final Duration? delay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final items = ref.watch(bucketItemsProvider).value ?? const [];
    final p = bucketProgress(items);
    final text = p.total == 0
        ? 'Places to see, food to try, things to do and dreams to chase.'
        : '${p.done} of ${p.total} done together';
    return PremiumCard(
      delay: delay,
      onTap: () {
        if (ensurePaired(context, ref)) context.push(Routes.bucket);
      },
      semanticLabel: 'Our bucket list. $text',
      child: Row(
        children: [
          Icon(Icons.checklist_rounded, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Our bucket list', style: theme.textTheme.titleMedium),
                Text(
                  text,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}
