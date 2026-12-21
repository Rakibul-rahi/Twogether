import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/premium_card.dart';
import '../../couple/application/couple_providers.dart';
import '../../doodle/domain/doodle_canvas.dart';
import '../../profile/application/profile_providers.dart';
import '../application/draw_providers.dart';
import '../application/game_providers.dart';
import '../data/draw_words.dart';
import '../domain/draw_level.dart';
import '../domain/draw_logic.dart';
import '../domain/draw_models.dart';
import '../domain/game_session.dart';
import '../../../core/widgets/screen_body.dart';
import '../../../core/widgets/adaptive.dart';
import 'widgets/draw_board.dart';
import 'widgets/game_notice.dart';

/// Draw & Guess on screen. The engine ([drawEngineProvider]) keeps the game moving; this shows the lobby,
/// the drawing round (pen for the drawer, guess box for the other), what each round was, and the final score.
class DrawGameView extends ConsumerStatefulWidget {
  const DrawGameView({
    super.key,
    required this.session,
    required this.onAgain,
    required this.onEnd,
  });

  final GameSession session;
  final VoidCallback onAgain;
  final VoidCallback onEnd;

  @override
  ConsumerState<DrawGameView> createState() => _DrawGameViewState();
}

class _DrawGameViewState extends ConsumerState<DrawGameView> {
  DoodleController _ctl = DoodleController();

  /// The storage number of each stroke in [_ctl], in order (undo and clear delete by number).
  final _ids = <int>[];
  int _nextN = 0;
  int? _round;
  bool _seeded = false;
  bool _sending = false;

  /// A finger is on the paper.
  bool _touching = false;
  bool _loggedDone = false;
  final _guess = TextEditingController();

  @override
  void dispose() {
    _ctl.dispose();
    _guess.dispose();
    super.dispose();
  }

  String get _sid => widget.session.id;

  /// A new round starts with an empty page.
  void _syncRound(int round) {
    if (_round == round) return;
    _round = round;
    final old = _ctl;
    _ctl = DoodleController();
    _ids.clear();
    _nextN = 0;
    _seeded = false;
    _guess.clear();
    SchedulerBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  /// Coming back into a round already in progress: continue from the strokes that were saved. Once per
  /// round, before the pen works, so new strokes never reuse a number and undone ones don't come back.
  void _seed(List<DrawStroke> saved) {
    if (_seeded) return;
    _seeded = true;
    if (saved.isEmpty) return;
    for (final s in saved) {
      _ctl.strokes.add(decodeStroke(s));
      _ids.add(s.n);
    }
    _nextN = saved.last.n + 1;
  }

  Future<void> _strokeEnd(int round) async {
    if (_ctl.strokes.length <= _ids.length) return;
    final stroke = _ctl.strokes.last;
    final n = _nextN++;
    _ids.add(n);
    final ok = await guarded(
      context,
      () => ref
          .read(drawActionsProvider)
          .addStroke(_sid, round, n, encodeStroke(stroke)),
      action: 'send your drawing',
    );
    if (!ok && mounted && _ids.isNotEmpty && _ids.last == n) {
      _ids.removeLast();
      _ctl.undo();
    }
  }

  Future<void> _undo(int round) async {
    if (_ids.isEmpty) return;
    final n = _ids.removeLast();
    _ctl.undo();
    await guarded(
      context,
      () => ref.read(drawActionsProvider).removeStrokes(_sid, round, [n]),
      action: 'undo that',
    );
  }

  Future<void> _clear(int round) async {
    final ns = List.of(_ids);
    _ids.clear();
    _ctl.clear();
    if (ns.isEmpty) return;
    await guarded(
      context,
      () => ref.read(drawActionsProvider).removeStrokes(_sid, round, ns),
      action: 'clear the page',
    );
  }

  Future<void> _skip(int round) => guarded(
    context,
    () => ref.read(drawActionsProvider).giveUp(_sid, round),
    action: 'skip this word',
  );

  Future<void> _choose(String word) => guarded(
    context,
    () => ref.read(drawChoiceProvider(_sid).notifier).choose(word),
    action: 'start the round',
  );

  Future<void> _send(int round) async {
    final text = _guess.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final ok = await guarded(
      context,
      () => ref.read(drawActionsProvider).guess(_sid, round, text),
      action: 'send your guess',
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (ok) _guess.clear();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final sid = _sid;
    ref.watch(drawEngineProvider(sid));
    final uid = ref.watch(currentUidProvider) ?? '';
    final partnerId = ref.watch(partnerIdProvider) ?? '';
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    final now =
        ref.watch(drawTickProvider).value ?? ref.read(drawNowProvider)();
    final roundsAsync = ref.watch(drawRoundsProvider(sid));

    if (session.status == GameStatus.ended) {
      return GameNotice(
        icon: Icons.flag_rounded,
        title: 'This game was ended',
        text: 'You can start a new one any time.',
        action: GradientButton(
          label: 'Play again',
          expanded: false,
          onPressed: widget.onAgain,
        ),
      );
    }
    if (roundsAsync.hasError && !roundsAsync.hasValue) {
      return GameNotice(
        icon: Icons.cloud_off_rounded,
        title: "Couldn't open the game",
        text: friendlyError(roundsAsync.error!, action: 'open this game'),
        action: GradientButton(
          label: 'Try again',
          expanded: false,
          onPressed: () => ref.invalidate(drawRoundsProvider(sid)),
        ),
      );
    }
    final rounds = roundsAsync.value;
    if (rounds == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final away = partnerSeemsAway(session, uid, partnerId, now);
    // Offline, I can't know whether my partner is there: the offline banner says what is wrong instead.
    final offline = ref.watch(gameOfflineProvider(sid)).value ?? false;
    final level = ref.watch(drawLevelProvider(sid));
    final score = ref.watch(drawScoreProvider(sid));
    final bonusRounds = ref.watch(drawBonusRoundsProvider(sid));
    final offer = ref.watch(drawChoiceProvider(sid));

    if (session.finishedAt != null) {
      if (!_loggedDone) {
        _loggedDone = true;
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            ref
                .read(analyticsProvider)
                .gameCompleted(kind: GameKind.draw.analyticsLabel);
          }
        });
      }
      return _Final(
        rounds: rounds,
        sessionId: sid,
        level: level,
        bonusRounds: bonusRounds,
        score: score,
        partner: partner,
        uid: uid,
        onAgain: widget.onAgain,
      );
    }

    Widget body;
    if (offer != null &&
        offer.round == rounds.length &&
        (rounds.isEmpty || rounds.last.isOver)) {
      body = _WordChoice(
        offer: offer,
        level: level,
        left: drawChooseTime - now.difference(offer.offeredAt),
        onChoose: _choose,
        onReroll: offer.rerolled
            ? null
            : () => ref.read(drawChoiceProvider(sid).notifier).reroll(),
      );
    } else if (rounds.isEmpty) {
      body = _Lobby(
        partner: partner,
        away: away,
        host: session.invitedBy == uid,
        partnerChooses: !iDrawRound(session, 0, uid),
        level: level,
      );
    } else {
      final current = rounds.last;
      _syncRound(current.number);
      final key = (sessionId: sid, round: current.number);
      final savedAsync = ref.watch(drawStrokesProvider(key));
      final saved = savedAsync.value ?? const [];
      final iDraw = current.drawerId == uid;
      if (iDraw && savedAsync.hasValue) _seed(saved);
      final startedAt = current.startedAt ?? now;
      final left = drawRemaining(startedAt, now, length: level.roundLength);
      final live = !current.isOver && left > Duration.zero;
      final word = ref.watch(drawWordProvider(key)).value;
      final guesses = ref.watch(drawGuessesProvider(key)).value ?? const [];
      final strokes = iDraw
          ? _ctl.strokes
          : [for (final s in saved) decodeStroke(s)];

      final header = _Header(
        round: current.number,
        total: session.roundCount,
        score: score,
        level: level,
        left: current.isOver ? null : left,
      );
      final role = Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xs,
        ),
        child: _RoleLine(
          iDraw: iDraw,
          over: current.isOver,
          word: word,
          partner: partner,
          onSkip: iDraw && live ? () => _skip(current.number) : null,
        ),
      );
      final board = Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: Center(
          child: iDraw && live && _seeded
              ? ListenableBuilder(
                  listenable: _ctl,
                  builder: (context, _) => DrawBoard(
                    strokes: _ctl.strokes,
                    controller: _ctl,
                    onStrokeEnd: () => _strokeEnd(current.number),
                    onTouch: (down) => setState(() => _touching = down),
                  ),
                )
              : DrawBoard(strokes: strokes),
        ),
      );
      final controls = Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.xs,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: current.isOver
            ? _RoundResult(
                round: current,
                level: level,
                word: word,
                partner: partner,
                nextDrawerIsMe: iDrawRound(session, current.number + 1, uid),
                last: current.number + 1 >= session.roundCount,
              )
            : iDraw
            ? ListenableBuilder(
                listenable: _ctl,
                builder: (context, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Guesses(guesses: guesses, partner: partner),
                    DrawTools(
                      controller: _ctl,
                      onUndo: () => _undo(current.number),
                      onClear: () => _clear(current.number),
                    ),
                  ],
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Guesses(guesses: guesses, partner: partner, mine: uid),
                  _GuessBox(
                    controller: _guess,
                    enabled: live && !_sending,
                    onSend: () => _send(current.number),
                  ),
                ],
              ),
      );
      final screen = MediaQuery.sizeOf(context);
      body = SafeArea(
        top: false,
        child: LayoutBuilder(
          // The whole screen decides, not the room left: the keyboard must not swap the layout while typing.
          builder: (context, box) => screen.width > screen.height
              // The paper has the full height, with everything else beside it.
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xs,
                        ),
                        child: board,
                      ),
                    ),
                    SizedBox(
                      width: (box.maxWidth * 0.42).clamp(288, 400),
                      child: SingleChildScrollView(
                        child: Column(children: [header, role, controls]),
                      ),
                    ),
                  ],
                )
              : isBigText(context)
              // No room for everything at once: the page scrolls, but not under the drawing finger.
              ? SingleChildScrollView(
                  physics: _touching
                      ? const NeverScrollableScrollPhysics()
                      : null,
                  child: Column(
                    children: [
                      ContentWidth(child: header),
                      ContentWidth(child: role),
                      SizedBox(height: box.maxWidth * 0.8, child: board),
                      ContentWidth(child: controls),
                    ],
                  ),
                )
              : Column(
                  children: [
                    ContentWidth(child: header),
                    ContentWidth(child: role),
                    Expanded(child: board),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: box.maxHeight * 0.6,
                      ),
                      child: SingleChildScrollView(
                        child: ContentWidth(child: controls),
                      ),
                    ),
                  ],
                ),
        ),
      );
    }

    return Column(
      children: [
        if (away && !offline)
          _AwayBanner(partner: partner, onEnd: widget.onEnd),
        Expanded(child: body),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.round,
    required this.total,
    required this.score,
    required this.level,
    required this.left,
  });

  final int round;
  final int total;
  final int score;
  final DrawLevel level;
  final Duration? left;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = left;
    final urgent = l != null && l <= const Duration(seconds: 10);
    String clock(Duration d) =>
        '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        0,
      ),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.md,
              children: [
                Text(
                  'ROUND ${round + 1} OF $total · ${level.title.toUpperCase()}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    letterSpacing: 1.4,
                  ),
                ),
                Text('Team score $score', style: theme.textTheme.labelMedium),
                if (l != null)
                  Semantics(
                    label: '${l.inSeconds} seconds left',
                    child: Text(
                      clock(l),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: urgent ? theme.colorScheme.error : null,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          LinearProgressIndicator(
            value: l == null
                ? 1
                : l.inMilliseconds / level.roundLength.inMilliseconds,
            borderRadius: BorderRadius.circular(8),
            color: urgent ? theme.colorScheme.error : null,
          ),
        ],
      ),
    );
  }
}

class _RoleLine extends StatelessWidget {
  const _RoleLine({
    required this.iDraw,
    required this.over,
    required this.word,
    required this.partner,
    required this.onSkip,
  });

  final bool iDraw;
  final bool over;
  final String? word;
  final String partner;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (over) {
      return Text(
        word == null ? '' : 'It was: $word',
        style: theme.textTheme.titleMedium,
        textAlign: TextAlign.center,
      );
    }
    if (!iDraw) {
      return Text(
        '$partner is drawing. What is it?',
        style: theme.textTheme.titleMedium,
        textAlign: TextAlign.center,
      );
    }
    return Row(
      children: [
        Expanded(
          child: Text(
            word == null
                ? 'Getting your word…'
                : isDrawBonusWord(word)
                ? 'Draw: $word ♥ bonus'
                : 'Draw: $word',
            style: theme.textTheme.titleMedium,
          ),
        ),
        if (onSkip != null)
          TextButton(onPressed: onSkip, child: const Text('Skip')),
      ],
    );
  }
}

/// What was guessed so far, newest last (a few lines).
class _Guesses extends StatelessWidget {
  const _Guesses({required this.guesses, required this.partner, this.mine});

  final List<DrawGuess> guesses;
  final String partner;

  /// My uid when I'm the guesser, so my own guesses read "You".
  final String? mine;

  @override
  Widget build(BuildContext context) {
    if (guesses.isEmpty) return const SizedBox(height: AppSpacing.xs);
    final theme = Theme.of(context);
    final recent = guesses.length > 3
        ? guesses.sublist(guesses.length - 3)
        : guesses;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Column(
        children: [
          for (final g in recent)
            Text(
              '${g.authorId == mine ? 'You' : partner}: ${g.text}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }
}

class _GuessBox extends StatelessWidget {
  const _GuessBox({
    required this.controller,
    required this.enabled,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: TextField(
          controller: controller,
          enabled: enabled,
          maxLength: 40,
          textInputAction: TextInputAction.send,
          onSubmitted: (_) => onSend(),
          decoration: const InputDecoration(
            hintText: 'Type your guess',
            hintMaxLines: 2,
            counterText: '',
          ),
        ),
      ),
      const SizedBox(width: AppSpacing.xs),
      IconButton.filled(
        tooltip: 'Send guess',
        onPressed: enabled ? onSend : null,
        icon: const Icon(Icons.send_rounded),
      ),
    ],
  );
}

class _Lobby extends StatelessWidget {
  const _Lobby({
    required this.partner,
    required this.away,
    required this.host,
    required this.partnerChooses,
    required this.level,
  });

  final String partner;
  final bool away;
  final bool host;

  /// My partner draws first, so they are choosing the word.
  final bool partnerChooses;
  final DrawLevel level;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CenteredBody(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.brush_rounded, size: 40, color: theme.colorScheme.primary),
          const SizedBox(height: AppSpacing.md),
          Text(
            away
                ? 'Waiting for $partner to join…'
                : partnerChooses
                ? '$partner is choosing a word…'
                : 'Getting ready…',
            style: theme.textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            away
                ? host
                      ? '$partner got an invite. The game starts as soon as they open it.'
                      : 'Waiting for $partner to be here too.'
                : '${level.title} level · ${level.roundLength.inSeconds} seconds a round. The first round starts in a moment.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const CircularProgressIndicator(),
        ],
      ),
    );
  }
}

class _AwayBanner extends StatelessWidget {
  const _AwayBanner({required this.partner, required this.onEnd});

  final String partner;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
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
              Expanded(
                child: Text(
                  '$partner seems to be away. The game waits for them.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              TextButton(onPressed: onEnd, child: const Text('End game')),
            ],
          ),
        ),
      ),
    );
  }
}

/// The drawer picks one of the offered words (the bonus one earns more), or asks once for new ones. The
/// first word is taken for them when the time to choose runs out.
class _WordChoice extends StatelessWidget {
  const _WordChoice({
    required this.offer,
    required this.level,
    required this.left,
    required this.onChoose,
    required this.onReroll,
  });

  final DrawOffer offer;
  final DrawLevel level;
  final Duration left;
  final ValueChanged<String> onChoose;
  final VoidCallback? onReroll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final seconds = left.isNegative ? 0 : left.inSeconds;
    return CenteredBody(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Your turn to draw',
            style: theme.textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Pick a word · ${level.title} · ${level.roundLength.inSeconds} s',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          for (final w in offer.words)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: OutlinedButton(
                onPressed: () => onChoose(w),
                child: Text(w),
              ),
            ),
          if (offer.bonus case final b?)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: FilledButton.tonalIcon(
                onPressed: () => onChoose(b),
                icon: const Icon(Icons.favorite_rounded),
                label: Text('$b · +$drawBonusPoints bonus'),
              ),
            ),
          if (onReroll != null)
            TextButton.icon(
              onPressed: onReroll,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('New words'),
            ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'If you don\'t choose, the first word is picked in $seconds s.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// What the round that just ended was worth, and who draws next.
class _RoundResult extends StatelessWidget {
  const _RoundResult({
    required this.round,
    required this.level,
    required this.word,
    required this.partner,
    required this.nextDrawerIsMe,
    required this.last,
  });

  final DrawRound round;
  final DrawLevel level;
  final String? word;
  final String partner;
  final bool nextDrawerIsMe;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final solved = round.status == DrawRoundStatus.solved;
    final bonus = solved && isDrawBonusWord(word);
    final points = drawRoundPoints(
      round,
      length: level.roundLength,
      bonusPoints: bonus ? drawBonusPoints : 0,
    );
    return PremiumCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            solved
                ? bonus
                      ? 'You got it! +$points ♥'
                      : 'You got it! +$points'
                : drawSkipped(round, length: level.roundLength)
                ? 'Skipped'
                : "Time's up",
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            last
                ? 'That was the last round.'
                : nextDrawerIsMe
                ? 'Next round: you draw.'
                : 'Next round: $partner draws.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// The score at the end, and every round: its word, who drew it, and what it earned.
class _Final extends ConsumerWidget {
  const _Final({
    required this.rounds,
    required this.sessionId,
    required this.level,
    required this.bonusRounds,
    required this.score,
    required this.partner,
    required this.uid,
    required this.onAgain,
  });

  final List<DrawRound> rounds;
  final String sessionId;
  final DrawLevel level;
  final Set<int> bonusRounds;
  final int score;
  final String partner;
  final String uid;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final solved = rounds
        .where((r) => r.status == DrawRoundStatus.solved)
        .length;
    return ScreenBody(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      children: [
        Center(child: Text('$score', style: theme.textTheme.displayMedium)),
        Center(
          child: Text(
            'points together · $solved of ${rounds.length} solved',
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Center(
          child: Text(
            bonusRounds.isEmpty
                ? '${level.title} level'
                : '${level.title} level · ${bonusRounds.length} ♥ bonus',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        for (final r in rounds)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: _FinalRound(
              round: r,
              level: level,
              sessionId: sessionId,
              by: r.drawerId == uid ? 'You' : partner,
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        GradientButton(label: 'Play again', onPressed: onAgain),
      ],
    );
  }
}

class _FinalRound extends ConsumerWidget {
  const _FinalRound({
    required this.round,
    required this.level,
    required this.sessionId,
    required this.by,
  });

  final DrawRound round;
  final DrawLevel level;
  final String sessionId;
  final String by;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final word = ref
        .watch(drawWordProvider((sessionId: sessionId, round: round.number)))
        .value;
    final solved = round.status == DrawRoundStatus.solved;
    final bonus = isDrawBonusWord(word);
    final points = drawRoundPoints(
      round,
      length: level.roundLength,
      bonusPoints: bonus ? drawBonusPoints : 0,
    );
    return PremiumCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      semanticLabel:
          'Round ${round.number + 1}, ${word ?? 'a word'}, drawn by $by, ${solved ? '$points points' : 'not solved'}',
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  word == null ? '…' : (bonus ? '$word ♥' : word),
                  style: theme.textTheme.titleMedium,
                ),
                Text(
                  'Drawn by $by',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Text(
            solved ? '+$points' : '–',
            style: theme.textTheme.titleMedium?.copyWith(
              color: solved ? theme.colorScheme.primary : null,
            ),
          ),
        ],
      ),
    );
  }
}
