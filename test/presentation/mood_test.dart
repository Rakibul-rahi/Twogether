import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/contrast.dart';
import 'package:couple/core/theme/mood_palette.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/widgets/mood_avatar.dart';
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
  AppUser user(
    String id, {
    String? mood,
    Duration ago = const Duration(hours: 1),
  }) => AppUser(
    id: id,
    displayName: id,
    mood: mood,
    moodUpdatedAt: mood == null ? null : now.subtract(ago),
  );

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
      expect(
        currentMood(
          user('a', mood: 'sad', ago: const Duration(hours: 23)),
          now,
        ),
        Mood.sad,
      );
      expect(
        currentMood(
          user('a', mood: 'sad', ago: const Duration(hours: 25)),
          now,
        ),
        isNull,
      );
      expect(currentMood(user('a'), now), isNull);
      expect(currentMood(null, now), isNull);
      // An unknown stored value (e.g. from a newer app version) is ignored, not a crash.
      expect(
        currentMood(
          AppUser(id: 'a', mood: 'new-mood', moodUpdatedAt: now),
          now,
        ),
        isNull,
      );
    });

    test('every mood has its own look, and the app theme carries it', () {
      final accents = {
        for (final m in Mood.values) MoodTheme.forMood(m).light.accent,
      };
      expect(accents.length, Mood.values.length);
      expect(MoodTheme.forMood(null).mood, isNull);
      for (final m in Mood.values) {
        final theme = AppTheme.light(MoodTheme.forMood(m));
        expect(theme.extension<MoodTheme>()!.mood, m);
        expect(
          theme.colorScheme.primary,
          MoodTheme.forMood(m).ink(Brightness.light),
        );
      }
      // Dark mode lifts the accent so it stays readable on charcoal.
      expect(
        MoodTheme.forMood(Mood.angry).accentFor(Brightness.dark),
        isNot(MoodTheme.forMood(Mood.angry).light.accent),
      );
    });

    test('the mood theme blends smoothly between two moods', () {
      final a = MoodTheme.forMood(Mood.calm), b = MoodTheme.forMood(Mood.angry);
      expect(a.lerp(b, 0).light.accent, a.light.accent);
      expect(a.lerp(b, 1).light.accent, b.light.accent);
      final mid = a.lerp(b, 0.5);
      expect(mid.light.accent, isNot(a.light.accent));
      expect(mid.light.accent, isNot(b.light.accent));
    });
  });

  group('palettes', () {
    test('every mood has its own light and dark version, with the product colours in light', () {
      const spec = {
        Mood.happy: (0xFFE5A52E, 0xFFFFF8E8),
        Mood.loved: (0xFFD85B83, 0xFFFFF0F4),
        Mood.calm: (0xFF65A99A, 0xFFEFF8F5),
        Mood.tired: (0xFF8295AD, 0xFFF1F4F8),
        Mood.sad: (0xFF778DC4, 0xFFF0F3FC),
        Mood.excited: (0xFFF07850, 0xFFFFF2EB),
        Mood.missing: (0xFF9B83C7, 0xFFF5F0FC),
        Mood.angry: (0xFFC96B62, 0xFFFDF0EE),
      };
      for (final m in Mood.values) {
        final t = MoodTheme.forMood(m);
        expect(
          (t.light.accent.toARGB32(), t.light.base.toARGB32()),
          spec[m],
          reason: m.label,
        );
        expect(
          t.light.base.computeLuminance(),
          greaterThan(0.85),
          reason: m.label,
        );
        expect(t.dark.base.computeLuminance(), lessThan(0.01), reason: m.label);
        // The same mood in both: the hue barely moves.
        final turn =
            (HSLColor.fromColor(t.light.accent).hue -
                    HSLColor.fromColor(t.dark.accent).hue)
                .abs();
        expect(turn > 180 ? 360 - turn : turn, lessThan(15), reason: m.label);
      }
      for (final b in Brightness.values) {
        expect(
          {for (final m in Mood.values) MoodTheme.forMood(m).palette(b).base}
              .length,
          Mood.values.length,
        );
        expect(
          {for (final m in Mood.values) MoodTheme.forMood(m).palette(b).accent}
              .length,
          Mood.values.length,
        );
      }
    });

    test('text and buttons are readable in every mood, light and dark', () {
      for (final b in Brightness.values) {
        for (final m in <Mood?>[null, ...Mood.values]) {
          final p = MoodPalette.forMood(m, b);
          for (final back in [
            ...p.backdrop,
            Color.alphaBlend(p.halo, p.backdrop.first),
            p.surface,
            p.raised,
          ]) {
            for (final text in [p.ink, p.quiet, p.danger]) {
              expect(
                contrastRatio(text, back),
                greaterThanOrEqualTo(4.5),
                reason: '$m $b',
              );
            }
          }
          for (final fill in p.accentGradient.colors) {
            expect(
              contrastRatio(p.onAccent, fill),
              greaterThanOrEqualTo(4),
              reason: '$m $b button',
            );
          }
        }
      }
    });

    testWidgets(
      'a new mood blends in over 350 ms, and so does switching light and dark',
      (tester) async {
        Widget app(Mood m, Brightness b) => MaterialApp(
          theme: AppTheme.forMood(m, b),
          themeAnimationDuration: AppMotion.mood,
          home: const Placeholder(),
        );
        Color base() =>
            MoodPalette.of(tester.element(find.byType(Placeholder))).base;
        await tester.pumpWidget(app(Mood.happy, Brightness.light));
        for (final (mood, b) in [
          (Mood.sad, Brightness.light),
          (Mood.sad, Brightness.dark),
        ]) {
          final from = base(), to = MoodTheme.forMood(mood).palette(b).base;
          await tester.pumpWidget(app(mood, b));
          await tester.pump(const Duration(milliseconds: 170));
          expect(base(), isNot(from));
          expect(base(), isNot(to));
          await tester.pump(const Duration(milliseconds: 200));
          expect(base(), to);
        }
      },
    );
  });

  group('providers', () {
    ProviderContainer make({
      String? coupleId = 'c1',
      required AppUser me,
      required AppUser partner,
    }) {
      final c = ProviderContainer(
        overrides: [
          currentUidProvider.overrideWithValue('me'),
          currentCoupleIdProvider.overrideWithValue(coupleId),
          currentUserProfileProvider.overrideWith((ref) => Stream.value(me)),
          partnerProfileProvider.overrideWith((ref) => Stream.value(partner)),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('only the partner mood colours the app; yours does not; unpaired stays neutral', () async {
      final fresh = DateTime.now();
      AppUser u(String id, String? mood) => AppUser(
        id: id,
        mood: mood,
        moodUpdatedAt: mood == null ? null : fresh,
      );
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

      final alone = make(
        coupleId: null,
        me: u('me', 'happy'),
        partner: u('you', 'calm'),
      );
      alone.listen(appMoodProvider, (_, _) {});
      await pumpEventQueue();
      expect(alone.read(appMoodProvider), isNull);
    });
  });

  group('Home mood', () {
    late _FakeUsers users;
    late List<String> events;

    Future<void> pump(
      WidgetTester tester, {
      String? partnerMood,
      String? myMood,
    }) async {
      tester.view.physicalSize = const Size(
        780,
        3200,
      ); // tall: your mood is below the quick actions and today's question
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      users = _FakeUsers();
      events = [];
      final fresh = DateTime.now();
      AppUser u(String id, String? mood) => AppUser(
        id: id,
        displayName: id == 'me' ? 'Me' : 'Sam Lee',
        coupleId: 'c1',
        mood: mood,
        moodUpdatedAt: mood == null ? null : fresh,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUidProvider.overrideWithValue('me'),
            currentCoupleIdProvider.overrideWithValue('c1'),
            userRepositoryProvider.overrideWithValue(users),
            analyticsProvider.overrideWithValue(
              AppAnalytics((name, _) async => events.add(name)),
            ),
            currentUserProfileProvider.overrideWith(
              (ref) => Stream.value(u('me', myMood)),
            ),
            partnerProfileProvider.overrideWith(
              (ref) => Stream.value(u('you', partnerMood)),
            ),
            currentCoupleProvider.overrideWith(
              (ref) =>
                  Stream.value(const Couple(id: 'c1', members: ['me', 'you'])),
            ),
            latestPartnerMomentProvider.overrideWith(
              (ref) => Stream.value(null),
            ),
            inviteLetterProvider.overrideWithValue(null),
          ],
          child: MaterialApp(theme: AppTheme.light(), home: const HomeScreen()),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('the hero shows what the partner feels', (tester) async {
      await pump(tester, partnerMood: 'sad');
      // The partner card's line: "<time> there · feeling sad · …".
      expect(find.textContaining('feeling sad'), findsOneWidget);
    });

    testWidgets('says so when the partner has not shared a mood', (
      tester,
    ) async {
      await pump(tester);
      expect(find.textContaining('feeling '), findsNothing);
      expect(find.textContaining('probably'), findsOneWidget);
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

    testWidgets('your own mood is a chip; clearing it removes it', (
      tester,
    ) async {
      await pump(tester, myMood: 'happy');
      expect(find.text('Feeling happy'), findsOneWidget);
      await tester.tap(find.text('Feeling happy'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear my mood'));
      await tester.pumpAndSettle();
      expect(users.calls, [('me', null)]);
      expect(events, isEmpty); // clearing isn't counted
    });

    testWidgets('both moods show at once, each in its own colour', (
      tester,
    ) async {
      await pump(tester, partnerMood: 'loved', myMood: 'sad');
      expect(find.textContaining('feeling loved'), findsOneWidget);
      expect(find.text('Feeling sad'), findsOneWidget);
      MoodPalette around(String text) =>
          MoodPalette.of(tester.element(find.text(text)));
      expect(
        around('Feeling sad').accent,
        MoodTheme.forMood(Mood.sad).light.accent,
      );
      final moods = tester
          .widgetList<MoodAvatar>(find.byType(MoodAvatar))
          .map((a) => (a.name, a.mood))
          .toSet();
      expect(moods, {('Me', Mood.sad), ('Sam Lee', Mood.loved)});
    });

    testWidgets('a failed save shows a friendly message, not the exception', (
      tester,
    ) async {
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
