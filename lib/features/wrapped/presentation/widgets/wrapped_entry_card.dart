import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/access_gate.dart';
import '../../../../core/widgets/premium_card.dart';
import '../../application/wrapped_providers.dart';

/// The way into Weekly Wrapped. On Home it only shows up on Sunday, until that week's has been opened
/// ([onlyWhenNew]); on the Together tab it is always there.
class WrappedEntryCard extends ConsumerWidget {
  const WrappedEntryCard({super.key, this.onlyWhenNew = false, this.delay});

  final bool onlyWhenNew;
  final Duration? delay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final announced = ref.watch(wrappedAnnouncedProvider);
    if (onlyWhenNew && !announced) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final week = ref.watch(wrapWeekProvider);
    final text = announced
        ? 'Your week is ready · ${week.label}'
        : 'Your week · ${week.label}';
    return Padding(
      padding: onlyWhenNew
          ? const EdgeInsets.only(bottom: AppSpacing.md)
          : EdgeInsets.zero,
      child: PremiumCard(
        delay: delay,
        onTap: () {
          if (ensurePaired(context, ref)) context.push(Routes.wrapped);
        },
        semanticLabel: 'Weekly Wrapped. $text',
        child: Row(
          children: [
            Icon(Icons.auto_awesome_rounded, color: theme.colorScheme.primary),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Weekly Wrapped', style: theme.textTheme.titleMedium),
                  Text(
                    text,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: announced
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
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
      ),
    );
  }
}
