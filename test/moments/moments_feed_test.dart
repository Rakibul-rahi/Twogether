import 'dart:async';

import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/utils/clock.dart';
import 'package:couple/core/widgets/access_gate.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/moments/application/moments_providers.dart';
import 'package:couple/features/moments/data/moments_repository.dart';
import 'package:couple/features/moments/domain/moment.dart';
import 'package:couple/features/moments/domain/moments_feed.dart';
import 'package:couple/features/moments/presentation/moments_screen.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _now = DateTime(2026, 12, 20, 18);

Moment moment(
  String id, {
  String author = 'you',
  DateTime? at,
  String? caption,
  Map<String, String> reactions = const {},
}) => Moment(
  id: id,
  authorId: author,
  type: MomentType.video, // a photo would be fetched from the network
  storagePath: 'p',
  mediaUrl: 'https://example.com/x.mp4',
  caption: caption,
  localDateKey: '2026-12-20',
  localMinutes: 600,
  reactions: reactions,
  createdAt: at,
);

class _FakeMoments implements MomentsRepository {
  final reacted = <(String, String?)>[];

  @override
  Future<void> react(
    String coupleId,
    String momentId,
    String uid,
    String? emoji,
  ) async => reacted.add((momentId, emoji));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('feed days', () {
    test(
      'groups newest-first moments by the day they were shared, in order',
      () {
        final days = groupByDay([
          moment('a', at: DateTime(2026, 12, 20, 9)),
          moment('b', at: DateTime(2026, 12, 20, 8)),
          moment('c', at: DateTime(2026, 12, 19, 23)),
          moment('d', at: DateTime(2026, 12, 3)),
        ], _now);
        expect(days.map((d) => d.moments.map((m) => m.id).join()), [
          'ab',
          'c',
          'd',
        ]);
      },
    );

    test('a moment still being saved counts as today', () {
      expect(
        groupByDay([moment('a')], _now).single.day,
        DateTime(2026, 12, 20),
      );
    });

    test('labels: Today, Yesterday, then the date', () {
      expect(dayLabel(DateTime(2026, 12, 20), _now), 'Today');
      expect(dayLabel(DateTime(2026, 12, 19), _now), 'Yesterday');
      expect(dayLabel(DateTime(2026, 12, 3), _now), 'Thu 3 Dec');
      expect(dayLabel(DateTime(2025, 12, 3), _now), 'Wed 3 Dec 2025');
    });
  });

  group('Moments tab', () {
    late _FakeMoments repo;

    Future<void> pump(
      WidgetTester tester, {
      Stream<List<Moment>>? feed,
      Access access = Access.paired,
    }) async {
      tester.view.physicalSize = const Size(780, 3600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      repo = _FakeMoments();
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            accessProvider.overrideWith((ref) => access),
            currentUidProvider.overrideWithValue('me'),
            currentCoupleIdProvider.overrideWithValue('c1'),
            currentUserProfileProvider.overrideWith(
              (ref) => Stream.value(
                const AppUser(id: 'me', displayName: 'Rakib Islam'),
              ),
            ),
            partnerProfileProvider.overrideWith(
              (ref) => Stream.value(
                const AppUser(id: 'you', displayName: 'Sam Lee'),
              ),
            ),
            momentsFeedProvider.overrideWith(
              (ref) => feed ?? Stream.value(const []),
            ),
            momentsRepositoryProvider.overrideWithValue(repo),
            clockProvider.overrideWith((ref) => Stream.value(_now)),
            analyticsProvider.overrideWithValue(AppAnalytics((_, _) async {})),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const MomentsScreen(),
          ),
        ),
      );
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    testWidgets('both partners moments in one feed, grouped by day', (
      tester,
    ) async {
      await pump(
        tester,
        feed: Stream.value([
          moment('a', at: DateTime(2026, 12, 20, 9), caption: 'Sunset call'),
          moment(
            'b',
            author: 'me',
            at: DateTime(2026, 12, 20, 8),
            caption: 'Coffee',
          ),
          moment('c', at: DateTime(2026, 12, 19, 22), caption: 'Late walk'),
        ]),
      );
      expect(find.text('TODAY'), findsOneWidget);
      expect(find.text('YESTERDAY'), findsOneWidget);
      expect(find.text('Sam'), findsNWidgets(2));
      expect(find.text('You'), findsOneWidget);
      expect(find.text('Sunset call'), findsOneWidget);
      expect(find.text('Coffee'), findsOneWidget);
      // their moments say it is their time; you can react to theirs, not to your own
      expect(find.textContaining('their time'), findsNWidgets(2));
      expect(find.text('React'), findsNWidgets(2));
    });

    testWidgets('empty: says so, with a way to share the first one', (
      tester,
    ) async {
      await pump(tester);
      expect(find.text('No moments yet'), findsOneWidget);
      expect(find.text('Share a moment'), findsOneWidget);
    });

    testWidgets('loading: a spinner', (tester) async {
      final never = StreamController<List<Moment>>();
      addTearDown(never.close);
      await pump(tester, feed: never.stream);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets(
      'error: a friendly message and Try again, never the raw error',
      (tester) async {
        final failing = StreamController<List<Moment>>();
        addTearDown(failing.close);
        await pump(tester, feed: failing.stream);
        failing.addError(Exception('boom'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Try again'), findsOneWidget);
        expect(find.textContaining('boom'), findsNothing);
      },
    );

    testWidgets(
      'react to their moment, and tapping your own pick takes it back',
      (tester) async {
        await pump(
          tester,
          feed: Stream.value([
            moment('a', at: DateTime(2026, 12, 20, 9)),
            moment(
              'b',
              at: DateTime(2026, 12, 20, 8),
              reactions: const {'me': '😍'},
            ),
          ]),
        );
        await tester.tap(find.text('React'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('🔥'));
        await tester.pumpAndSettle();
        expect(repo.reacted, [('a', '🔥')]);
        await tester.tap(find.text('Change'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('😍').last);
        await tester.pumpAndSettle();
        expect(repo.reacted.last, ('b', null));
      },
    );

    testWidgets('a full page offers earlier moments', (tester) async {
      await pump(
        tester,
        feed: Stream.value([
          for (var i = 0; i < momentsPageSize; i++)
            moment('m$i', at: DateTime(2026, 12, 20, 9, 59 - i)),
        ]),
      );
      await tester.scrollUntilVisible(
        find.text('Show earlier moments'),
        500,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Show earlier moments'), findsOneWidget);
    });

    testWidgets('before pairing, the guest sees what Moments is for', (
      tester,
    ) async {
      await pump(tester, access: Access.guest);
      expect(find.text('Your days, side by side'), findsOneWidget);
    });
  });
}
