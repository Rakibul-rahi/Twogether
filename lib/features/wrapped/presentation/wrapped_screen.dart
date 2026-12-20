import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/network_photo.dart';
import '../../couple/application/couple_providers.dart';
import '../../play/domain/game_session.dart';
import '../application/wrapped_providers.dart';
import '../domain/wrapped_logic.dart';

/// Your week in a few swipeable pages: questions, streak, games, memories, the reaction you used most and
/// the moment you loved most.
class WrappedScreen extends ConsumerStatefulWidget {
  const WrappedScreen({super.key});

  @override
  ConsumerState<WrappedScreen> createState() => _WrappedScreenState();
}

class _WrappedScreenState extends ConsumerState<WrappedScreen> {
  final _pages = PageController();
  int _page = 0;
  bool _announced = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// Once the numbers are in: remember it was opened (Home stops announcing it) and log it.
  void _opened(WrapWeek week) {
    if (_announced) return;
    _announced = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(wrappedSeenProvider.notifier).markSeen(week);
      ref.read(analyticsProvider).wrappedViewed();
    });
  }

  void _go(int to) => _pages.animateToPage(
    to,
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppMotion.calm,
    curve: Curves.easeOutCubic,
  );

  @override
  Widget build(BuildContext context) {
    final wrapped = ref.watch(wrappedProvider);
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    return Scaffold(
      appBar: AppBar(title: const Text('Weekly Wrapped')),
      body: wrapped.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_rounded, size: 40),
                const SizedBox(height: AppSpacing.md),
                Text(
                  friendlyError(e, action: 'load your week'),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                GradientButton(
                  label: 'Try again',
                  expanded: false,
                  onPressed: () => ref.invalidate(wrappedProvider),
                ),
              ],
            ),
          ),
        ),
        data: (w) {
          _opened(w.week);
          final pages = wrappedPages(w, partner);
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.maxContentWidth + AppSpacing.lg * 2,
              ),
              child: Column(
            children: [
              Expanded(
                child: PageView(
                  controller: _pages,
                  onPageChanged: (i) => setState(() => _page = i),
                  children: [for (final p in pages) _PageView(page: p)],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.xs,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _Dots(count: pages.length, current: _page),
                      const SizedBox(height: AppSpacing.sm),
                      GradientButton(
                        label: _page == pages.length - 1 ? 'Done' : 'Next',
                        onPressed: () => _page == pages.length - 1
                            ? Navigator.of(context).maybePop()
                            : _go(_page + 1),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          ),
          );
        },
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Semantics(
      label: 'Page ${current + 1} of $count',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            Container(
              width: i == current ? 18 : 8,
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                color: i == current ? primary : primary.withValues(alpha: 0.25),
              ),
            ),
        ],
      ),
    );
  }
}

/// What one page says.
class WrapPage {
  const WrapPage({
    required this.icon,
    required this.eyebrow,
    required this.big,
    required this.caption,
    this.lines = const [],
    this.photoUrl,
  });

  final IconData icon;
  final String eyebrow;

  /// The number, or a word, shown huge.
  final String big;
  final String caption;
  final List<String> lines;
  final String? photoUrl;
}

/// The pages for [w], in order. A quiet week gets a short, kind one.
List<WrapPage> wrappedPages(Wrapped w, String partner) {
  String plural(int n, String one, String many) => n == 1 ? one : many;
  final intro = WrapPage(
    icon: Icons.auto_awesome_rounded,
    eyebrow: 'YOUR WEEK',
    big: w.week.label,
    caption: 'You and $partner, in a few pages.',
  );
  const outro = WrapPage(
    icon: Icons.favorite_rounded,
    eyebrow: 'SEE YOU NEXT SUNDAY',
    big: 'Together',
    caption: 'Another week of the two of you.',
  );
  if (w.isQuiet) {
    return [
      intro,
      WrapPage(
        icon: Icons.nightlight_round,
        eyebrow: 'A QUIET WEEK',
        big: 'Rest',
        caption: 'Nothing to count this week. Answer today\'s question or play a game and next week will have more to tell.',
      ),
      outro,
    ];
  }
  final dates = w.gamesByKind[GameKind.date] ?? 0;
  final games = <String>[
    if (dates > 0) '$dates ${plural(dates, 'date night', 'date nights')}',
    if (w.topGame != null) 'Most played: ${w.topGame!.title}',
    if (w.bestDrawScore != null) 'Best Draw & Guess score: ${w.bestDrawScore}',
    if (w.quizzes > 0)
      '${w.quizzes} ${plural(w.quizzes, 'quiz', 'quizzes')} revealed',
  ];
  final memories = <String>[
    'You ${w.momentsMine} · $partner ${w.momentsPartner}',
    if (w.milestones > 0)
      '${w.milestones} ${plural(w.milestones, 'milestone', 'milestones')} added',
    if (w.bucketDone > 0)
      '${w.bucketDone} bucket list ${plural(w.bucketDone, 'item', 'items')} ticked off',
  ];
  final fav = w.favorite;
  return [
    intro,
    WrapPage(
      icon: Icons.question_answer_rounded,
      eyebrow: 'DAILY QUESTIONS',
      big: '${w.bothAnsweredDays}',
      caption: w.bothAnsweredDays == 0
          ? 'No day with both of your answers yet. Tomorrow is a fresh start.'
          : plural(
              w.bothAnsweredDays,
              'day you both answered the daily question',
              'days you both answered the daily question',
            ),
      lines: [if (w.bothAnsweredDays > 0) 'out of 7'],
    ),
    WrapPage(
      icon: Icons.local_fire_department_rounded,
      eyebrow: 'CONNECTION STREAK',
      big: '${w.streak}${w.streak >= wrapStreakLookback ? '+' : ''}',
      caption: w.streak == 0
          ? 'Answer the daily question on the same day to start a streak.'
          : '${plural(w.streak, 'day in a row', 'days in a row')} of answering the daily question together',
    ),
    WrapPage(
      icon: Icons.sports_esports_rounded,
      eyebrow: 'GAMES',
      big: '${w.gamesFinished}',
      caption: w.gamesFinished == 0
          ? 'No game finished this week. Try Would You Rather tonight.'
          : plural(
              w.gamesFinished,
              'game finished together',
              'games finished together',
            ),
      lines: games,
    ),
    WrapPage(
      icon: Icons.photo_library_rounded,
      eyebrow: 'MEMORIES',
      big: '${w.momentsTotal}',
      caption: plural(
        w.momentsTotal,
        'moment shared this week',
        'moments shared this week',
      ),
      lines: memories,
    ),
    WrapPage(
      icon: Icons.emoji_emotions_rounded,
      eyebrow: 'MOST USED REACTION',
      big: w.topReaction?.emoji ?? '—',
      caption: w.topReaction == null
          ? 'No reactions on your moments this week.'
          : 'Used ${w.topReaction!.count} ${plural(w.topReaction!.count, 'time', 'times')}',
    ),
    WrapPage(
      icon: Icons.favorite_rounded,
      eyebrow: 'FAVORITE MOMENT',
      big: fav == null ? '—' : '',
      caption: fav == null
          ? 'React to a moment and it can become your favorite of the week.'
          : fav.reactions >= 2
          ? 'You both loved this one'
          : 'The moment that got a reaction',
      lines: [if ((fav?.moment.caption ?? '').isNotEmpty) fav!.moment.caption!],
      photoUrl: fav?.moment.type.name == 'photo' ? fav?.moment.mediaUrl : null,
    ),
    outro,
  ];
}

class _PageView extends StatelessWidget {
  const _PageView({required this.page});

  final WrapPage page;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        0,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.hero),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            theme.colorScheme.primaryContainer,
            theme.colorScheme.surfaceContainerLowest,
          ],
        ),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 360),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(page.icon, size: 36, color: theme.colorScheme.primary),
              const SizedBox(height: AppSpacing.md),
              Text(
                page.eyebrow,
                style: theme.textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.6,
                  color: theme.colorScheme.onSurface, // the card's tint is strong here
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              if (page.photoUrl != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  child: SizedBox(
                    height: 240,
                    width: double.infinity,
                    child: NetworkPhoto(url: page.photoUrl!, square: 700),
                  ),
                )
              else if (page.big.isNotEmpty)
                Text(
                  page.big,
                  style: theme.textTheme.displayLarge,
                  textAlign: TextAlign.center,
                ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                page.caption,
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              for (final line in page.lines) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  line,
                  style: theme.textTheme.bodyMedium, // not muted: the card's tint is strong here
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
