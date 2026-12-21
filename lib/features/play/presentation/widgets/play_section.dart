import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/widgets/access_gate.dart';
import '../../application/game_providers.dart';
import '../../../couple/application/couple_providers.dart';
import '../../domain/game_info.dart';
import '../../domain/game_session.dart';
import '../play_start.dart';
import 'game_card.dart';

/// "Play Together" on the Together tab: three games to start right now (they change day to day), how many
/// are waiting for you, and the way to all the games.
class PlaySection extends ConsumerStatefulWidget {
  const PlaySection({super.key});

  @override
  ConsumerState<PlaySection> createState() => _PlaySectionState();
}

class _PlaySectionState extends ConsumerState<PlaySection> {
  GameKind? _starting;

  Future<void> _start(GameKind kind) async {
    if (!ensurePaired(context, ref)) return;
    setState(() => _starting = kind);
    await startGameFlow(context, ref, kind);
    if (mounted) setState(() => _starting = null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    final waiting = ref.watch(gameHubProvider).yourTurn.length;
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      'PLAY TOGETHER',
                      style: theme.textTheme.labelSmall?.copyWith(
                        letterSpacing: 1.4,
                      ),
                    ),
                  ),
                  if (waiting > 0)
                    Text(
                      '$waiting waiting for you',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                ],
              ),
            ),
            TextButton(
              onPressed: () {
                if (ensurePaired(context, ref)) context.push(Routes.play);
              },
              child: const Text('All games'),
            ),
          ],
        ),
        for (final (i, info) in featuredGames(now).indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            // The heading above is part of the tab. The cards never take the mood's colours: they keep the
            // app's own heart pink here (as in the design), and the games' violet once inside.
            child: Theme(
              data: AppTheme.neutral(Theme.of(context).brightness),
              child: GameCard(
                info: info,
                partner: partner,
                delay: Duration(milliseconds: 60 * (i + 1)),
                busy: _starting == info.kind,
                onPlay: _starting != null ? null : () => _start(info.kind),
              ),
            ),
          ),
      ],
    );
  }
}
