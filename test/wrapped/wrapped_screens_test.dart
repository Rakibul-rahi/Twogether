import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/utils/clock.dart';
import 'package:couple/core/widgets/network_photo.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/moments/domain/moment.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:couple/features/play/domain/game_session.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:couple/features/together/domain/daily_question.dart';
import 'package:couple/features/wrapped/application/wrapped_providers.dart';
import 'package:couple/features/wrapped/data/wrapped_repository.dart';
import 'package:couple/features/wrapped/domain/wrapped_logic.dart';
import 'package:couple/features/wrapped/presentation/widgets/wrapped_entry_card.dart';
import 'package:couple/features/wrapped/presentation/wrapped_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeWrapped implements WrappedRepository {
  _FakeWrapped(this.source);

  WrapSource source;
  Object? error;
  int loads = 0;
  WrapWeek? lastWeek;

  @override
  Future<WrapSource> load(String coupleId, WrapWeek week) async {
    loads++;
    lastWeek = week;
    await Future<void>.delayed(
      const Duration(milliseconds: 200),
    ); // like a real read: the spinner shows first
    if (error != null) throw error!;
    return source;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _sunday = DateTime.utc(2026, 12, 20, 9);

DailyQuestion _q(String key) => DailyQuestion(
  id: key,
  text: 'Q',
  revealed: true,
  answeredBy: const ['me', 'you'],
);

Moment _m(
  String id, {
  String by = 'me',
  Map<String, String> reactions = const {},
  String? caption,
}) => Moment(
  id: id,
  authorId: by,
  type: MomentType.photo,
  storagePath: 'p',
  mediaUrl:
      'https://res.cloudinary.com/demo/image/upload/v1/couples/c1/moments/$id/media',
  caption: caption,
  localDateKey: '2026-12-16',
  localMinutes: 600,
  reactions: reactions,
  createdAt: DateTime.utc(2026, 12, 16, 10),
);

GameSession _g(String id, GameKind kind) => GameSession(
  id: id,
  kind: kind,
  packId: 'p',
  roundCount: 2,
  invitedBy: 'me',
  progress: const {'me': 2, 'you': 2},
);

WrapSource _fullWeek() => WrapSource(
  questions: [for (var d = 20; d >= 14; d--) _q('2026-12-$d')],
  moments: [
    _m('1', reactions: {'me': '❤️', 'you': '😍'}, caption: 'Sunset call'),
    _m('2', by: 'you', reactions: {'me': '❤️'}),
    _m('3'),
  ],
  games: [
    _g('a', GameKind.wyr),
    _g('b', GameKind.wyr),
    _g('c', GameKind.trivia),
  ],
  drawScores: const {'d': 21},
  quizzesRevealed: 1,
  milestonesAdded: 2,
);

void main() {
  setUp(() {
    NetworkPhoto.testMode = true;
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() => NetworkPhoto.testMode = false);

  group('the pages', () {
    Wrapped wrapped(WrapSource s) =>
        buildWrapped(week: wrapWeekFor(_sunday), myUid: 'me', source: s);
    String all(List<WrapPage> pages) => [
      for (final p in pages)
        '${p.eyebrow}|${p.big}|${p.caption}|${p.lines.join('|')}',
    ].join('\n');

    test('a full week tells each story in order', () {
      final pages = wrappedPages(wrapped(_fullWeek()), 'Sara');
      expect(pages.map((p) => p.eyebrow), [
        'YOUR WEEK',
        'DAILY QUESTIONS',
        'CONNECTION STREAK',
        'GAMES',
        'MEMORIES',
        'MOST USED REACTION',
        'FAVORITE MOMENT',
        'SEE YOU NEXT SUNDAY',
      ]);
      final text = all(pages);
      expect(pages.first.big, '14–20 Dec');
      expect(
        text,
        contains('7|days you both answered the daily question|out of 7'),
      );
      expect(
        text,
        contains('7|days in a row of answering the daily question together'),
      );
      expect(
        text,
        contains(
          '3|games finished together|Most played: Would You Rather|Best Draw & Guess score: 21|1 quiz revealed',
        ),
      );
      expect(
        text,
        contains(
          '3|moments shared this week|You 2 · Sara 1|2 milestones added',
        ),
      );
      expect(text, contains('❤️|Used 2 times'));
      expect(pages[6].caption, 'You both loved this one');
      expect(pages[6].lines, ['Sunset call']);
      expect(pages[6].photoUrl, isNotNull);
    });

    test('a quiet week is three short pages, kind and without zeros', () {
      final pages = wrappedPages(wrapped(const WrapSource()), 'Sara');
      expect(pages.map((p) => p.eyebrow), [
        'YOUR WEEK',
        'A QUIET WEEK',
        'SEE YOU NEXT SUNDAY',
      ]);
      // no number on any page is a bare zero (the week's own "20" is not one)
      for (final p in pages) {
        expect(p.big, isNot('0'));
        expect(p.lines, isNot(contains('0')));
      }
    });

    test(
      'one of something reads singular, and nothing reads as an invitation',
      () {
        final w = wrapped(
          WrapSource(questions: [_q('2026-12-20')], moments: [_m('1')]),
        );
        final text = all(wrappedPages(w, 'Sara'));
        expect(text, contains('1|day you both answered the daily question'));
        expect(text, contains('1|day in a row'));
        expect(text, contains('1|moment shared this week'));
        expect(
          text,
          contains('No game finished this week. Try Would You Rather tonight.'),
        );
        expect(text, contains('No reactions on your moments this week.'));
        expect(
          text,
          contains(
            'React to a moment and it can become your favorite of the week.',
          ),
        );
      },
    );

    test('a streak at the limit reads as "60+"', () {
      final qs = [
        for (var i = 0; i < 60; i++)
          _q(
            wrapDayKey(DateTime.utc(2026, 12, 20).subtract(Duration(days: i))),
          ),
      ];
      final pages = wrappedPages(wrapped(WrapSource(questions: qs)), 'Sara');
      expect(pages[2].big, '60+');
    });

    test('a favorite that only one of us reacted to is described honestly', () {
      final w = wrapped(
        WrapSource(
          moments: [
            _m('1', reactions: {'you': '❤️'}),
          ],
        ),
      );
      expect(
        wrappedPages(w, 'Sara')[6].caption,
        'The moment that got a reaction',
      );
    });
  });

  group('the screen', () {
    late _FakeWrapped repo;
    late List<String> events;

    setUp(() {
      repo = _FakeWrapped(_fullWeek());
      events = [];
    });

    Future<void> pump(
      WidgetTester tester, {
      List<Override> overrides = const [],
    }) async {
      tester.view.physicalSize = const Size(780, 2000);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUidProvider.overrideWithValue('me'),
            currentCoupleIdProvider.overrideWithValue('c1'),
            partnerProfileProvider.overrideWith(
              (ref) => Stream.value(
                const AppUser(id: 'you', displayName: 'Sara Khan'),
              ),
            ),
            wrappedRepositoryProvider.overrideWithValue(repo),
            wrapWeekProvider.overrideWithValue(wrapWeekFor(_sunday)),
            analyticsProvider.overrideWithValue(
              AppAnalytics((n, p) async => events.add(n)),
            ),
            ...overrides,
          ],
          child: MaterialApp(
            theme: AppTheme.light(MoodTheme.forMood(Mood.loved)),
            home: const WrappedScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
    }

    testWidgets('loading, then the week; it reads the right week', (
      tester,
    ) async {
      await pump(tester);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await settle(tester);
      expect(find.text('14–20 Dec'), findsOneWidget);
      expect(find.text('YOUR WEEK'), findsOneWidget);
      expect(repo.loads, 1);
      expect(repo.lastWeek, wrapWeekFor(_sunday));
    });

    testWidgets('Next walks through the pages and the last one says Done', (
      tester,
    ) async {
      await pump(tester);
      await settle(tester);
      for (final eyebrow in [
        'DAILY QUESTIONS',
        'CONNECTION STREAK',
        'GAMES',
        'MEMORIES',
        'MOST USED REACTION',
        'FAVORITE MOMENT',
        'SEE YOU NEXT SUNDAY',
      ]) {
        await tester.tap(find.text('Next'));
        await settle(tester);
        expect(find.text(eyebrow), findsOneWidget, reason: eyebrow);
      }
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('Next'), findsNothing);
    });

    testWidgets('swiping works too, and the dots say where you are', (
      tester,
    ) async {
      await pump(tester);
      await settle(tester);
      await tester.drag(find.byType(PageView), const Offset(-300, 0));
      await settle(tester);
      expect(find.text('DAILY QUESTIONS'), findsOneWidget);
      expect(find.bySemanticsLabel('Page 2 of 8'), findsOneWidget);
    });

    testWidgets(
      'opening it is logged once, with no numbers, and remembered for Home',
      (tester) async {
        await pump(tester);
        await settle(tester);
        await tester.tap(find.text('Next'));
        await settle(tester);
        expect(events, ['wrapped_viewed']);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('wrapped_seen_week'), '2026-12-14');
      },
    );

    testWidgets('a quiet week shows three pages', (tester) async {
      repo.source = const WrapSource();
      await pump(tester);
      await settle(tester);
      await tester.tap(find.text('Next'));
      await settle(tester);
      expect(find.text('A QUIET WEEK'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await settle(tester);
      expect(find.text('Done'), findsOneWidget);
    });

    testWidgets('error: a kind message with Try again, never the raw error', (
      tester,
    ) async {
      repo.error = StateError('PERMISSION_DENIED secret');
      await pump(tester);
      await settle(tester);
      expect(find.textContaining("Couldn't load your week"), findsOneWidget);
      expect(find.textContaining('PERMISSION'), findsNothing);
      expect(events, isEmpty);
      repo.error = null;
      await tester.tap(find.text('Try again'));
      await settle(tester);
      expect(find.text('YOUR WEEK'), findsOneWidget);
      expect(repo.loads, 2);
    });
  });

  group('announcing it on Home', () {
    Future<ProviderContainer> container({
      required DateTime now,
      Map<String, Object> prefs = const {},
    }) async {
      SharedPreferences.setMockInitialValues(prefs);
      final c = ProviderContainer(
        overrides: [clockProvider.overrideWith((ref) => Stream.value(now))],
      );
      addTearDown(c.dispose);
      c.listen(clockProvider, (_, _) {});
      c.listen(wrappedSeenProvider, (_, _) {});
      await c.read(wrappedSeenProvider.future);
      await Future<void>.delayed(Duration.zero);
      return c;
    }

    test('on Sunday, until that week is opened', () async {
      final c = await container(now: _sunday);
      expect(c.read(wrappedAnnouncedProvider), isTrue);
      await c.read(wrappedSeenProvider.notifier).markSeen(wrapWeekFor(_sunday));
      expect(c.read(wrappedAnnouncedProvider), isFalse);
    });

    test('not on any other day', () async {
      for (final d in [14, 15, 16, 17, 18, 19, 21]) {
        final c = await container(now: DateTime.utc(2026, 12, d, 12));
        expect(c.read(wrappedAnnouncedProvider), isFalse, reason: 'Dec $d');
      }
    });

    test('last Sunday being opened does not hide this Sunday', () async {
      final c = await container(
        now: DateTime.utc(2026, 12, 27, 8),
        prefs: {'wrapped_seen_week': '2026-12-14'},
      );
      expect(c.read(wrappedAnnouncedProvider), isTrue);
    });

    test('the week follows the clock', () async {
      final c = await container(now: DateTime.utc(2026, 12, 23));
      expect(c.read(wrapWeekProvider).firstKey, '2026-12-14');
    });
  });

  group('the card', () {
    Future<void> pumpCard(
      WidgetTester tester, {
      required bool onlyWhenNew,
      required DateTime now,
      Map<String, Object> prefs = const {},
    }) async {
      SharedPreferences.setMockInitialValues(prefs);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [clockProvider.overrideWith((ref) => Stream.value(now))],
          child: MaterialApp(
            theme: AppTheme.light(MoodTheme.forMood(Mood.loved)),
            home: Scaffold(body: WrappedEntryCard(onlyWhenNew: onlyWhenNew)),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('on Together it is always there, with the week', (
      tester,
    ) async {
      await pumpCard(
        tester,
        onlyWhenNew: false,
        now: DateTime.utc(2026, 12, 23),
      );
      expect(find.text('Weekly Wrapped'), findsOneWidget);
      expect(find.text('Your week · 14–20 Dec'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('on Home it appears on Sunday and says it is ready', (
      tester,
    ) async {
      await pumpCard(tester, onlyWhenNew: true, now: _sunday);
      expect(find.text('Your week is ready · 14–20 Dec'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('on Home it stays away on other days, and once opened', (
      tester,
    ) async {
      await pumpCard(
        tester,
        onlyWhenNew: true,
        now: DateTime.utc(2026, 12, 23),
      );
      expect(find.text('Weekly Wrapped'), findsNothing);
      await pumpCard(
        tester,
        onlyWhenNew: true,
        now: _sunday,
        prefs: {'wrapped_seen_week': '2026-12-14'},
      );
      expect(find.text('Weekly Wrapped'), findsNothing);
    });
  });
}
