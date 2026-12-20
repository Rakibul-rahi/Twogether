import 'package:couple/core/analytics/analytics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef Event = (String, Map<String, Object>?);

void main() {
  late List<Event> events;
  late AppAnalytics analytics;

  setUp(() {
    events = [];
    analytics = AppAnalytics((name, parameters) async => events.add((name, parameters)));
  });

  test('each method sends exactly its documented event', () {
    analytics
      ..signUp()
      ..logIn()
      ..accountDeleted()
      ..screen('our_day')
      ..pairCodeCreated(hasMessage: true)
      ..pairingCompleted(hadMessage: false)
      ..unpaired()
      ..momentShared(type: 'video', hasCaption: true)
      ..tapSent()
      ..profilePhotoSet()
      ..moodSet()
      ..albumCreated()
      ..albumPhotoAdded()
      ..milestoneAdded()
      ..doodleSent()
      ..widgetPhotoPinned()
      ..answerSubmitted()
      ..quizInvited()
      ..quizAnswered()
      ..quizReminded()
      ..gameStarted(kind: 'wyr')
      ..gameStarted(kind: 'likely')
      ..gameStarted(kind: 'sentence')
      ..gameStarted(kind: 'trivia')
      ..gameStarted(kind: 'draw')
      ..bucketItemAdded(category: 'food')
      ..bucketItemDone()
      ..wrappedViewed()
      ..dateStarted(theme: 'cozy_v1')
      ..dateCompleted(theme: 'dreams_v1')
      ..gameCompleted(kind: 'wyr')
      ..gameAbandoned(kind: 'wyr')
      ..messageSent(kind: 'photo')
      ..messageUnsent()
      ..chatMuted(muted: true)
      ..letterSent(unlockType: 'date')
      ..letterOpened();
    List<Object?> ev(String name, [Map<String, Object>? params]) => [name, params];
    expect(events.map((e) => [e.$1, e.$2]).toList(), [
      ev('sign_up', {'method': 'email'}),
      ev('login', {'method': 'email'}),
      ev('account_deleted'),
      ev('screen_view', {'firebase_screen': 'our_day', 'firebase_screen_class': 'Flutter'}),
      ev('pair_code_created', {'has_message': 1}),
      ev('pairing_completed', {'had_message': 0}),
      ev('unpaired'),
      ev('moment_shared', {'type': 'video', 'has_caption': 1}),
      ev('tap_sent'),
      ev('profile_photo_set'),
      ev('mood_set'),
      ev('album_created'),
      ev('album_photo_added'),
      ev('milestone_added'),
      ev('doodle_sent'),
      ev('widget_photo_pinned'),
      ev('answer_submitted'),
      ev('quiz_invited'),
      ev('quiz_answered'),
      ev('quiz_reminded'),
      ev('game_started', {'kind': 'wyr'}),
      ev('game_started', {'kind': 'likely'}),
      ev('game_started', {'kind': 'sentence'}),
      ev('game_started', {'kind': 'trivia'}),
      ev('game_started', {'kind': 'draw'}),
      ev('bucket_item_added', {'category': 'food'}),
      ev('bucket_item_done'),
      ev('wrapped_viewed'),
      ev('date_started', {'theme': 'cozy_v1'}),
      ev('date_completed', {'theme': 'dreams_v1'}),
      ev('game_completed', {'kind': 'wyr'}),
      ev('game_abandoned', {'kind': 'wyr'}),
      ev('message_sent', {'kind': 'photo'}),
      ev('message_unsent'),
      ev('chat_muted', {'muted': 1}),
      ev('letter_sent', {'unlock_type': 'date'}),
      ev('letter_opened'),
    ]);
  });

  test('parameters are only ever labels from a fixed set or 0/1 flags: nothing free-form can be sent', () {
    // Try to smuggle personal text through every string parameter.
    analytics
      ..momentShared(type: 'Alice at home <alice@example.com>', hasCaption: false)
      ..letterSent(unlockType: 'Open when you miss me, love Bob')
      ..gameStarted(kind: 'Would You Rather with Bob')
      ..bucketItemAdded(category: 'Dinner at Alice\'s')
      ..dateStarted(theme: 'Our anniversary in Paris');
    expect(events[0].$2, {'type': 'other', 'has_caption': 0});
    expect(events[1].$2, {'unlock_type': 'other'});
    expect(events[2].$2, {'kind': 'other'});
    expect(events[3].$2, {'category': 'other'});
    expect(events[4].$2, {'theme': 'other'});

    // Every parameter name and value across all events is on the allowlist.
    analytics
      ..signUp()
      ..logIn()
      ..screen('home')
      ..pairCodeCreated(hasMessage: true)
      ..pairingCompleted(hadMessage: true)
      ..momentShared(type: 'photo', hasCaption: true)
      ..letterSent(unlockType: 'mood')
      ..gameCompleted(kind: 'wyr')
      ..bucketItemAdded(category: 'dreams')
      ..dateStarted(theme: 'cozy_v1');
    const allowedKeys = {'theme', 'category', 'kind', 'method', 'firebase_screen', 'firebase_screen_class', 'has_message', 'had_message', 'type', 'has_caption', 'unlock_type'};
    const allowedStrings = {'cozy_v1', 'dreams', 'wyr', 'likely', 'sentence', 'trivia', 'draw', 'email', 'Flutter', 'home', 'other', 'photo', 'video', 'mood', 'date'};
    for (final (_, params) in events) {
      for (final MapEntry(:key, :value) in (params ?? {}).entries) {
        expect(allowedKeys, contains(key));
        if (value is String) {
          expect(allowedStrings, contains(value), reason: '$key=$value');
        } else {
          expect(value, anyOf(0, 1), reason: '$key=$value');
        }
      }
    }
  });

  test('a failing analytics backend never throws into the app', () async {
    final broken = AppAnalytics((_, _) => Future<void>.error(StateError('analytics down')));
    expect(broken.tapSent, returnsNormally);
    await Future<void>.delayed(Duration.zero); // the error is swallowed, not unhandled
    final throwsSync = AppAnalytics((_, _) async => throw StateError('x'));
    expect(throwsSync.signUp, returnsNormally);
  });

  group('collection setting', () {
    test('collects only when allowed and not in a debug build', () {
      expect(shouldCollectAnalytics(userEnabled: true, isDebug: false), isTrue);
      expect(shouldCollectAnalytics(userEnabled: false, isDebug: false), isFalse);
      expect(shouldCollectAnalytics(userEnabled: true, isDebug: true), isFalse);
      expect(shouldCollectAnalytics(userEnabled: false, isDebug: true), isFalse);
    });

    test('defaults to on, persists the choice and tells the platform', () async {
      SharedPreferences.setMockInitialValues({});
      final calls = <bool>[];
      final container = ProviderContainer(overrides: [
        analyticsCollectionProvider.overrideWithValue((enabled) async => calls.add(enabled)),
      ]);
      addTearDown(container.dispose);

      expect(await container.read(analyticsEnabledProvider.future), isTrue);
      await container.read(analyticsEnabledProvider.notifier).setEnabled(false);
      expect(container.read(analyticsEnabledProvider).value, isFalse);
      expect((await SharedPreferences.getInstance()).getBool(analyticsPrefKey), isFalse);
      expect(calls, [false]); // and never true: tests run as debug builds

      // A new session reads the saved choice.
      final next = ProviderContainer(overrides: [analyticsCollectionProvider.overrideWithValue((_) async {})]);
      addTearDown(next.dispose);
      expect(await next.read(analyticsEnabledProvider.future), isFalse);
    });
  });
}
