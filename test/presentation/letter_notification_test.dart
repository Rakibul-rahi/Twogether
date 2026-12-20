import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:couple/app/notification_routing.dart';
import 'package:couple/app/router.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/firebase/firebase_providers.dart';
import 'package:couple/features/letters/application/letters_providers.dart';
import 'package:couple/features/letters/data/letters_repository.dart';
import 'package:couple/features/letters/domain/letter.dart';
import 'package:couple/features/letters/presentation/letter_detail_screen.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class _FakeMessaging implements FirebaseMessaging {
  _FakeMessaging(this.initial);
  final RemoteMessage? initial;
  @override
  Future<RemoteMessage?> getInitialMessage() async => initial;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Letters the way the rules serve them: the recipient can't read the body until the letter is opened.
class _FakeLetters extends Fake implements LettersRepository {
  _FakeLetters(Letter? letter) : _letter = letter;

  Letter? _letter;
  final _changes = StreamController<Letter?>.broadcast();
  final reads = <String>[];
  final opened = <String>[];
  bool refuse = false;

  @override
  Stream<Letter?> watchLetter(String coupleId, String id) async* {
    yield _letter?.id == id ? _letter : null;
    yield* _changes.stream;
  }

  @override
  Future<LetterContent?> readContent(String coupleId, String id) async {
    reads.add(id);
    if (refuse ||
        (_letter?.recipientId == 'me' &&
            _letter?.status != LetterStatus.opened)) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
      );
    }
    return LetterContent(
      id: id,
      authorId: 'partner',
      body: 'Here is a joke for you.',
    );
  }

  @override
  Future<void> open(String coupleId, String id) async {
    opened.add(id);
    _letter = _letter!.copyWith(status: LetterStatus.opened);
    _changes.add(_letter);
  }
}

Letter _letter({
  LetterStatus status = LetterStatus.unlocked,
  UnlockType unlock = UnlockType.mood,
  DateTime? at,
}) => Letter(
  id: 'L1',
  authorId: 'partner',
  recipientId: 'me',
  title: 'Open when you need a laugh',
  unlockType: unlock,
  status: status,
  unlockAt: at,
);

const _tap = RemoteMessage(data: {'type': 'letter', 'letterId': 'L1'});

void main() {
  Future<(GoRouter, StreamController<RemoteMessage>)> start(
    WidgetTester tester,
    _FakeLetters letters, {
    RemoteMessage? initial,
    Stream<AppUser?>? profile,
    bool settle = true,
  }) async {
    final router = GoRouter(
      initialLocation: Routes.home,
      routes: [
        GoRoute(path: Routes.home, builder: (_, _) => const Text('Home')),
        GoRoute(
          path: Routes.letters,
          builder: (_, _) => const Text('All letters'),
          routes: [
            GoRoute(
              path: ':id',
              builder: (_, state) =>
                  LetterDetailScreen(letterId: state.pathParameters['id']!),
            ),
          ],
        ),
      ],
    );
    final opened = StreamController<RemoteMessage>.broadcast();
    addTearDown(opened.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          routerProvider.overrideWithValue(router),
          messagingProvider.overrideWithValue(_FakeMessaging(initial)),
          notificationOpenedProvider.overrideWithValue(opened.stream),
          lettersRepositoryProvider.overrideWithValue(letters),
          currentUidProvider.overrideWithValue('me'),
          currentUserProfileProvider.overrideWith(
            (ref) =>
                profile ??
                Stream.value(
                  const AppUser(id: 'me', displayName: 'Me', coupleId: 'c1'),
                ),
          ),
          analyticsProvider.overrideWithValue(AppAnalytics((_, _) async {})),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            ref.watch(notificationRoutingProvider);
            return MaterialApp.router(routerConfig: router);
          },
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump();
    }
    return (router, opened);
  }

  String path(GoRouter r) => r.routerDelegate.currentConfiguration.uri.path;

  testWidgets(
    'an unlocked letter tapped from the background opens on its page, and then shows',
    (tester) async {
      final letters = _FakeLetters(_letter());
      final (router, opened) = await start(tester, letters);
      opened.add(_tap);
      await tester.pumpAndSettle(); // would time out on an endless spinner
      expect(path(router), '/memories/letters/L1');
      expect(find.text('Open when you need a laugh'), findsOneWidget);
      expect(
        letters.reads,
        isEmpty,
        reason: 'the body is not read before it is opened: the rules refuse it',
      );

      await tester.tap(find.text('Open letter'));
      await tester.pumpAndSettle();
      expect(letters.opened, ['L1']);
      expect(find.text('Here is a joke for you.'), findsOneWidget);
    },
  );

  testWidgets(
    'an opened letter that started the app shows at once, even if the profile loads late',
    (tester) async {
      final profile = StreamController<AppUser?>();
      addTearDown(profile.close);
      final (router, _) = await start(
        tester,
        _FakeLetters(_letter(status: LetterStatus.opened)),
        initial: _tap,
        profile: profile.stream,
        settle: false,
      );
      expect(path(router), '/memories/letters/L1');
      expect(
        find.byType(CircularProgressIndicator),
        findsOneWidget,
      ); // waiting for who we are, not "missing"

      profile.add(const AppUser(id: 'me', displayName: 'Me', coupleId: 'c1'));
      await tester.pumpAndSettle();
      expect(find.text('Here is a joke for you.'), findsOneWidget);
    },
  );

  testWidgets('a letter still sealed says so and leads to the list', (
    tester,
  ) async {
    final letters = _FakeLetters(
      _letter(
        status: LetterStatus.sealed,
        unlock: UnlockType.date,
        at: DateTime(2099, 2, 14),
      ),
    );
    final (router, _) = await start(tester, letters, initial: _tap);
    expect(
      find.textContaining('stays sealed until February 14, 2099'),
      findsOneWidget,
    );
    expect(find.text('Open letter'), findsNothing);
    expect(letters.reads, isEmpty);

    await tester.tap(find.text('See all letters'));
    await tester.pumpAndSettle();
    expect(path(router), Routes.letters);
  });

  testWidgets('a letter that is gone says so instead of loading forever', (
    tester,
  ) async {
    await start(tester, _FakeLetters(null), initial: _tap);
    expect(find.text('This letter isn\'t here any more.'), findsOneWidget);
    expect(find.text('See all letters'), findsOneWidget);
  });

  testWidgets(
    'a refused read shows an error with "Try again" at once, not a retrying spinner',
    (tester) async {
      final letters = _FakeLetters(_letter(status: LetterStatus.opened))
        ..refuse = true;
      await start(
        tester,
        letters,
        initial: _tap,
      ); // pumpAndSettle would time out while Riverpod retried
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Try again'), findsOneWidget);
      expect(letters.reads, [
        'L1',
      ], reason: 'tried once, not retried behind a spinner');
    },
  );
}
