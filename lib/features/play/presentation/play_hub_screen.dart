import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/game_theme.dart';
import '../../../core/utils/clock.dart';
import '../../../core/widgets/screen_body.dart';
import '../../couple/application/couple_providers.dart';
import '../../quiz/presentation/quiz_format.dart';
import '../../quiz/presentation/widgets/quiz_cards.dart';
import '../../quiz/presentation/widgets/quiz_status_chip.dart';
import '../application/game_providers.dart';
import '../domain/game_info.dart';
import '../domain/game_logic.dart';
import '../domain/game_session.dart';
import '../../profile/application/profile_providers.dart';
import '../application/play_sync.dart';
import 'play_nav.dart';
import 'play_start.dart';
import 'widgets/date_night_card.dart';
import 'widgets/game_card.dart';

/// Together Mode: pick a game to play with your partner, and see the ones in progress.
class PlayHubScreen extends StatelessWidget {
  const PlayHubScreen({super.key});

  @override
  Widget build(BuildContext context) => const GameArea(child: _PlayHub());
}

class _PlayHub extends ConsumerStatefulWidget {
  const _PlayHub();

  @override
  ConsumerState<_PlayHub> createState() => _PlayHubState();
}

class _PlayHubState extends ConsumerState<_PlayHub> {
  GameKind? _starting;

  /// The filter above the games: a category, "on a call", or neither (all).
  GameCategory? _category;
  bool _onCall = false;

  Future<void> _start(GameKind kind) async {
    setState(() => _starting = kind);
    await startGameFlow(context, ref, kind);
    if (mounted) setState(() => _starting = null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    final uid = ref.watch(currentUidProvider) ?? '';
    final sessions = ref.watch(gameSessionsProvider);
    final hub = ref.watch(gameHubProvider);
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final games = gamesWhere(category: _category, onCall: _onCall);
    final again = playAgainKinds(sessions.value ?? const [], uid);

    final children = <Widget>[
      Text(
        'Play together. Every answer stays hidden until you have both picked.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      // During a call: answer each round together, or at your own pace.
      if (PlayNav.of(context).inCall) ...[
        Card(
          margin: EdgeInsets.zero,
          child: SwitchListTile(
            title: const Text('Play in sync'),
            subtitle: Text(
              ref.watch(playInSyncProvider)
                  ? 'Each round waits for $partner, so you answer together.'
                  : 'Go at your own pace; $partner can catch up.',
            ),
            value: ref.watch(playInSyncProvider),
            onChanged: ref.read(playInSyncProvider.notifier).set,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      const _Heading('Date night'),
      DateNightCard(partner: partner, delay: const Duration(milliseconds: 40)),
      const SizedBox(height: AppSpacing.md),
      const _Heading('Games'),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _FilterChip(
              label: 'All',
              selected: _category == null && !_onCall,
              onSelected: () => setState(() {
                _category = null;
                _onCall = false;
              }),
            ),
            for (final c in usedCategories())
              _FilterChip(
                label: c.label,
                selected: _category == c,
                onSelected: () => setState(() {
                  _category = _category == c ? null : c;
                  _onCall = false;
                }),
              ),
            _FilterChip(
              label: 'On a call',
              icon: Icons.videocam_rounded,
              selected: _onCall,
              onSelected: () => setState(() {
                _onCall = !_onCall;
                _category = null;
              }),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      if (again.isNotEmpty) ...[
        Wrap(
          spacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Play again', style: theme.textTheme.labelLarge),
            for (final k in again)
              ActionChip(
                avatar: Icon(gameIcon(k), size: 18),
                label: Text(k.title),
                onPressed: _starting != null ? null : () => _start(k),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
      ],
      for (final (i, info) in games.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: GameCard(
            info: info,
            partner: partner,
            delay: Duration(milliseconds: 60 * (i + 1)),
            busy: _starting == info.kind,
            onPlay: _starting != null ? null : () => _start(info.kind),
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
                onTap: () => PlayNav.of(context).open(s.id),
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

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: AppSpacing.xs),
    child: ChoiceChip(
      avatar: icon == null ? null : Icon(icon, size: 18),
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
    ),
  );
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
