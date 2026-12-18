import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/clock.dart';
import '../../../core/widgets/premium_card.dart';
import '../../../core/widgets/screen_body.dart';
import '../../couple/application/couple_providers.dart';
import '../../quiz/presentation/quiz_format.dart';
import '../../quiz/presentation/widgets/quiz_cards.dart';
import '../../quiz/presentation/widgets/quiz_status_chip.dart';
import '../application/game_providers.dart';
import '../domain/game_session.dart';
import 'date_screen.dart';

/// Together Mode: pick a game to play with your partner, and see the ones in progress.
class PlayHubScreen extends ConsumerStatefulWidget {
  const PlayHubScreen({super.key});

  @override
  ConsumerState<PlayHubScreen> createState() => _PlayHubScreenState();
}

class _PlayHubScreenState extends ConsumerState<PlayHubScreen> {
  GameKind? _starting;

  Future<void> _start(GameKind kind) async {
    final router = GoRouter.of(context);
    setState(() => _starting = kind);
    String? id;
    final ok = await guarded(context, () async {
      id = await ref.read(gameActionsProvider).start(kind);
    }, action: 'start the game');
    if (!mounted) return;
    setState(() => _starting = null);
    if (!ok || id == null) return;
    ref.read(analyticsProvider).gameStarted(kind: kind.analyticsLabel);
    router.push(Routes.playGame(id!));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    final sessions = ref.watch(gameSessionsProvider);
    final hub = ref.watch(gameHubProvider);
    final now = ref.watch(clockProvider).value ?? DateTime.now();

    final children = <Widget>[
      Text(
        'Play together. Every answer stays hidden until you have both picked.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      const _Heading('Date night'),
      PremiumCard(
        delay: const Duration(milliseconds: 40),
        onTap: () => showDateThemePicker(context),
        semanticLabel: 'Plan a Virtual Date Night with $partner',
        child: Row(
          children: [
            Icon(Icons.nightlife_rounded, color: theme.colorScheme.primary),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(GameKind.date.title, style: theme.textTheme.titleMedium),
                  Text(
                    GameKind.date.blurb,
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
      ),
      const SizedBox(height: AppSpacing.md),
      const _Heading('Start a game'),
      for (final (i, kind) in GameKind.playable.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: PremiumCard(
            delay: Duration(milliseconds: 60 * (i + 1)),
            onTap: _starting != null ? null : () => _start(kind),
            semanticLabel: 'Start ${kind.title} with $partner',
            child: Row(
              children: [
                Icon(_icon(kind), color: theme.colorScheme.primary),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(kind.title, style: theme.textTheme.titleMedium),
                      Text(
                        kind.blurb,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_starting == kind)
                  const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Icon(
                    Icons.chevron_right_rounded,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
              ],
            ),
          ),
        ),
      const SizedBox(height: AppSpacing.md),
    ];

    if (sessions.hasError && !sessions.hasValue) {
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Column(
            children: [
              Text(
                friendlyError(sessions.error!, action: 'load your games'),
                textAlign: TextAlign.center,
              ),
              TextButton(
                onPressed: () => ref.invalidate(gameSessionsProvider),
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    } else if (sessions.isLoading && !sessions.hasValue) {
      children.add(
        const Padding(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    } else if (hub.isEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Text(
            'No games yet. Start one and $partner gets an invite.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    } else {
      void section(
        String title,
        List<GameSession> list,
        String Function(GameSession) subtitle,
        QuizStatusChip chip,
      ) {
        if (list.isEmpty) return;
        children.add(_Heading(title));
        for (final (i, s) in list.indexed) {
          children.add(
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: QuizSessionCard(
                title: s.kind.title,
                subtitle: subtitle(s),
                chip: chip,
                delay: Duration(milliseconds: 60 * i),
                onTap: () => context.push(Routes.playGame(s.id)),
              ),
            ),
          );
        }
      }

      section(
        'Your turn',
        hub.yourTurn,
        (s) => 'Started ${quizWhen(s.createdAt, now)}',
        const QuizStatusChip(
          label: 'Your turn',
          icon: Icons.edit_rounded,
          highlight: true,
        ),
      );
      section(
        'Waiting for $partner',
        hub.waiting,
        (s) => 'You finished · ${quizWhen(s.createdAt, now)}',
        QuizStatusChip(
          label: 'Waiting for $partner',
          icon: Icons.hourglass_top_rounded,
        ),
      );
      section(
        'Results',
        hub.finished,
        (s) => quizWhen(s.createdAt, now),
        const QuizStatusChip(
          label: 'See results',
          icon: Icons.favorite_rounded,
          highlight: true,
        ),
      );
      section(
        'Ended',
        hub.over,
        (s) => 'Started ${quizWhen(s.createdAt, now)}',
        const QuizStatusChip(label: 'Over', icon: Icons.schedule_rounded),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Play together')),
      body: ScreenBody(children: children),
    );
  }
}

IconData _icon(GameKind kind) => switch (kind) {
  GameKind.wyr => Icons.compare_arrows_rounded,
  GameKind.likely => Icons.how_to_vote_rounded,
  GameKind.sentence => Icons.edit_note_rounded,
  GameKind.trivia => Icons.psychology_alt_rounded,
  GameKind.draw => Icons.brush_rounded,
  GameKind.date => Icons.nightlife_rounded,
  GameKind.unknown => Icons.sports_esports_rounded,
};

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
