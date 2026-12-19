import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/mood/application/mood_providers.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:couple/features/home/presentation/home_screen.dart';
import 'package:couple/features/couple/domain/couple.dart';
import 'package:couple/features/letters/application/letters_providers.dart';
import 'package:couple/features/moments/application/moments_providers.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/data/user_repository.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeUsers implements UserRepository {
  final calls = <(String, String?)>[];
  bool fail = false;

  @override
  Future<void> setMood(String uid, String? moodKey) async {
    if (fail) throw Exception('offline');
    calls.add((uid, moodKey));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final now = DateTime(2026, 12, 12, 12);
  AppUser user(String id, {String? mood, Duration ago = const Duration(hours: 1)}) =>
      AppUser(id: id, displayName: id, mood: mood, moodUpdatedAt: mood == null ? null : now.subtract(ago));

  group('mood logic', () {
    test('keys are unique and round-trip', () {
      expect(Mood.values.map((m) => m.key).toSet().length, Mood.values.length);
      for (final m in Mood.values) {
        expect(Mood.fromKey(m.key), m);
      }
      expect(Mood.fromKey('furious'), isNull);
      expect(Mood.fromKey(null), isNull);
    });

    test('a mood counts for 24 hours, then fades', () {
      expect(currentMood(user('a', mood: 'sad'), now), Mood.sad);
      expect(currentMood(user('a', mood: 'sad', ago: const Duration(hours: 23)), now), Mood.sad);
      expect(currentMood(user('a', mood: 'sad', ago: const Duration(hours: 25)), now), isNull);
      expect(currentMood(user('a'), now), isNull);
      expect(currentMood(null, now), isNull);
      // An unknown stored value (e.g. from a newer app version) is ignored, not a crash.
      expect(currentMood(AppUser(id: 'a', mood: 'new-mood', moodUpdatedAt: now), now), isNull);
    });

    test('every mood has its own look, and the app theme carries it', () {
      final accents = {for (final m in Mood.values) MoodTheme.forMood(m).accent};
      expect(accents.length, Mood.values.length);
      expect(MoodTheme.forMood(null).mood, isNull);
      for (final m in Mood.values) {
        final theme = AppTheme.light(MoodTheme.forMood(m));
        expect(theme.extension<MoodTheme>()!.mood, m);
        expect(theme.colorScheme.primary, MoodTheme.forMood(m).ink(Brightness.light));
      }
      // Dark mode lifts the accent so it stays readable on charcoal.
      expect(MoodTheme.forMood(Mood.angry).accentFor(Brightness.dark), isNot(MoodTheme.forMood(Mood.angry).accent));
    });

    test('the mood theme blends smoothly between two moods', () {
      final a = MoodTheme.forMood(Mood.calm), b = MoodTheme.forMood(Mood.angry);
      expect(a.lerp(b, 0).accent, a.accent);
      expect(a.lerp(b, 1).accent, b.accent);
      final mid = a.lerp(b, 0.5);
      expect(mid.accent, isNot(a.accent));
      expect(mid.accent, isNot(b.accent));
    });
  });

  group('providers', () {
    ProviderContainer make({String? coupleId = 'c1', required AppUser me, required AppUser partner}) {
      final c = ProviderContainer(overrides: [
        currentUidProvider.overrideWithValue('me'),
        currentCoupleIdProvider.overrideWithValue(coupleId),
        currentUserProfileProvider.overrideWith((ref) => Stream.value(me)),
        partnerProfileProvider.overrideWith((ref) => Stream.value(partner)),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    test('only the partner mood colours the app; yours does not; unpaired stays neutral', () async {
      final fresh = DateTime.now();
      AppUser u(String id, String? mood) => AppUser(id: id, mood: mood, moodUpdatedAt: mood == null ? null : fresh);
      final paired = make(me: u('me', null), partner: u('you', 'calm'));
      paired.listen(appMoodProvider, (_, _) {});
      await pumpEventQueue();
      expect(paired.read(partnerMoodProvider), Mood.calm);
      expect(paired.read(myMoodProvider), isNull);
      expect(paired.read(appMoodProvider), Mood.calm);

      final mineOnly = make(me: u('me', 'happy'), partner: u('you', null));
      mineOnly.listen(appMoodProvider, (_, _) {});
      mineOnly.listen(myMoodProvider, (_, _) {});
      await pumpEventQueue();
      expect(mineOnly.read(myMoodProvider), Mood.happy);
      expect(mineOnly.read(appMoodProvider), isNull);

      final alone = make(coupleId: null, me: u('me', 'happy'), partner: u('you', 'calm'));
      alone.listen(appMoodProvider, (_, _) {});
      await pumpEventQueue();
      expect(alone.read(appMoodProvider), isNull);
    });
  });

  group('Home mood', () {
    late _FakeUsers users;
    late List<String> events;

    Future<void> pump(WidgetTester tester, {String? partnerMood, String? myMood}) async {
      tester.view.physicalSize = const Size(780, 3200); // tall: your mood is below the quick actions and today's question
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      users = _FakeUsers();
      events = [];
      final fresh = DateTime.now();
      AppUser u(String id, String? mood) =>
          AppUser(id: id, displayName: id == 'me' ? 'Me' : 'Sam Lee', coupleId: 'c1', mood: mood, moodUpdatedAt: mood == null ? null : fresh);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          currentUidProvider.overrideWithValue('me'),
          currentCoupleIdProvider.overrideWithValue('c1'),
          userRepositoryProvider.overrideWithValue(users),
          analyticsProvider.overrideWithValue(AppAnalytics((name, _) async => events.add(name))),
          currentUserProfileProvider.overrideWith((ref) => Stream.value(u('me', myMood))),
          partnerProfileProvider.overrideWith((ref) => Stream.value(u('you', partnerMood))),
          currentCoupleProvider.overrideWith((ref) => Stream.value(const Couple(id: 'c1', members: ['me', 'you']))),
          latestPartnerMomentProvider.overrideWith((ref) => Stream.value(null)),
          inviteLetterProvider.overrideWithValue(null),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const HomeScreen()),
      ));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('the hero shows what the partner feels', (tester) async {
      await pump(tester, partnerMood: 'sad');
      expect(find.text('Feeling sad'), findsOneWidget);
      expect(find.text('Quiet for now'), findsNothing);
    });

    testWidgets('says so when the partner has not shared a mood', (tester) async {
      await pump(tester);
      expect(find.text('Quiet for now'), findsOneWidget);
      expect(find.text('Set your mood'), findsOneWidget);
    });

    testWidgets('picking a mood saves it', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Set your mood'));
      await tester.pumpAndSettle();
      expect(find.text('How are you feeling?'), findsOneWidget);
      await tester.tap(find.text('Loved'));
      await tester.pumpAndSettle();
      expect(users.calls, [('me', 'loved')]);
      expect(events, ['mood_set']);
      expect(find.text('How are you feeling?'), findsNothing);
    });

    testWidgets('your own mood is a chip; clearing it removes it', (tester) async {
      await pump(tester, myMood: 'happy');
      expect(find.text('You · Happy'), findsOneWidget);
      await tester.tap(find.text('You · Happy'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear my mood'));
      await tester.pumpAndSettle();
      expect(users.calls, [('me', null)]);
      expect(events, isEmpty); // clearing isn't counted
    });

    testWidgets('a failed save shows a friendly message, not the exception', (tester) async {
      await pump(tester);
      users.fail = true;
      await tester.tap(find.text('Set your mood'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Calm'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Exception'), findsNothing);
      expect(find.byType(SnackBar), findsOneWidget);
    });
  });
}
