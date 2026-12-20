import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../application/game_providers.dart';
import '../../domain/game_session.dart';

/// Says that I'm offline, above an open game (nothing while the server can be reached).
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offline = ref.watch(gameOfflineProvider(session.id)).value ?? false;
    if (!offline) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final live = session.kind.isLive || session.kind.isDate;
    return Semantics(
      liveRegion: true,
      child: Material(
        color: theme.colorScheme.errorContainer,
        child: SafeArea(
          top: false,
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.cloud_off_rounded,
                  size: 18,
                  color: theme.colorScheme.onErrorContainer,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    live ? "You're offline. Reconnecting…" : "You're offline. What you lock in is sent when you reconnect.",
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
