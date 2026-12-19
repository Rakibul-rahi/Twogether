// Every screen outside the games, in light and dark mode and under every mood: is the text readable on what is
// behind it? (The games: test/play/game_contrast_test.dart.)
// To look at them: flutter test test/presentation/app_contrast_test.dart --dart-define=OUT=<dir>
import 'dart:io';
import 'dart:ui' as ui;

import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/utils/clock.dart';
import 'package:couple/core/widgets/access_gate.dart';
import 'package:couple/core/widgets/animated_gradient_background.dart';
import 'package:couple/core/widgets/network_photo.dart';
import 'package:couple/core/widgets/soft_banner.dart';
import 'package:couple/features/album/application/album_providers.dart';
import 'package:couple/features/album/domain/album.dart';
import 'package:couple/features/album/presentation/album_detail_screen.dart';
import 'package:couple/features/album/presentation/albums_screen.dart';
import 'package:couple/features/auth/presentation/sign_in_screen.dart';
import 'package:couple/features/bucket/application/bucket_providers.dart';
import 'package:couple/features/bucket/domain/bucket_item.dart';
import 'package:couple/features/bucket/presentation/bucket_editor.dart';
import 'package:couple/features/bucket/presentation/bucket_list_screen.dart';
import 'package:couple/features/chat/application/chat_providers.dart';
import 'package:couple/features/chat/domain/chat_message.dart';
import 'package:couple/features/chat/presentation/chat_screen.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/couple/domain/couple.dart';
import 'package:couple/features/doodle/application/doodle_providers.dart';
import 'package:couple/features/doodle/domain/doodle.dart';
import 'package:couple/features/doodle/presentation/doodle_screen.dart';
import 'package:couple/features/doodle/presentation/doodles_screen.dart';
import 'package:couple/features/home/presentation/home_screen.dart';
import 'package:couple/features/letters/application/letters_providers.dart';
import 'package:couple/features/letters/data/letters_repository.dart';
import 'package:couple/features/letters/domain/letter.dart';
import 'package:couple/features/letters/presentation/invite_message_screen.dart';
import 'package:couple/features/letters/presentation/letter_detail_screen.dart';
import 'package:couple/features/letters/presentation/letters_screen.dart';
import 'package:couple/features/letters/presentation/write_letter_screen.dart';
import 'package:couple/features/love/presentation/love_banner.dart';
import 'package:couple/features/memories/presentation/memories_screen.dart';
import 'package:couple/features/moments/application/moments_providers.dart';
import 'package:couple/features/moments/domain/moment.dart';
import 'package:couple/features/moments/presentation/moments_screen.dart';
import 'package:couple/features/mood/application/mood_providers.dart';
import 'package:couple/features/mood/domain/mood.dart';
import 'package:couple/features/mood/presentation/mood_picker.dart';
import 'package:couple/features/onboarding/presentation/onboarding_screen.dart';
import 'package:couple/features/pairing/presentation/pairing_screen.dart';
import 'package:couple/features/play/application/game_providers.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:couple/features/quiz/application/quiz_providers.dart';
import 'package:couple/features/quiz/domain/quiz_session.dart';
import 'package:couple/features/quiz/presentation/quiz_hub_screen.dart';
import 'package:couple/features/quiz/presentation/quiz_play_screen.dart';
import 'package:couple/features/quiz/presentation/quiz_result_screen.dart';
import 'package:couple/features/settings/presentation/settings_screen.dart';
import 'package:couple/features/timeline/application/timeline_providers.dart';
import 'package:couple/features/timeline/domain/milestone.dart';
import 'package:couple/features/timeline/presentation/milestone_editor.dart';
import 'package:couple/features/timeline/presentation/timeline_screen.dart';
import 'package:couple/features/together/application/together_providers.dart';
import 'package:couple/features/together/domain/daily_question.dart';
import 'package:couple/features/together/presentation/together_screen.dart';
import 'package:couple/features/wrapped/application/wrapped_providers.dart';
import 'package:couple/features/wrapped/domain/wrapped_logic.dart';
import 'package:couple/features/wrapped/presentation/wrapped_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../bucket/bucket_fakes.dart';
import '../chat/chat_fakes.dart';
import '../contrast_helper.dart';
import '../play/game_fakes.dart';
import '../quiz/quiz_fakes.dart' show FakeQuizzes, QuizAnswersFor;

const _out = String.fromEnvironment('OUT');
const _photo =
    'https://res.cloudinary.com/demo/image/upload/v1/couples/c1/albums/a1/p1.jpg';
final _now = DateTime(2026, 12, 20, 19, 30); // a Sunday: Wrapped is announced

class _Letters extends Fake implements LettersRepository {
  @override
  Stream<Letter?> watchLetter(String coupleId, String id) => Stream.value(
    const Letter(
      id: 'l1',
      authorId: 'you',
      recipientId: 'me',
      title: 'Open when you join',
      unlockType: UnlockType.mood,
      status: LetterStatus.opened,
    ),
  );
  @override
  Future<LetterContent?> readContent(String coupleId, String id) async =>
      const LetterContent(
        id: 'l1',
        authorId: 'you',
        body: 'I miss our Sundays.',
      );
}

QuizSession _quiz(
  String id, {
  String by = 'you',
  List<String> answeredBy = const [],
  bool revealed = false,
  int daysAgo = 0,
}) => QuizSession(
  id: id,
  quizId: 'deep_talk_v1',
  quizTitle: 'Deep talk',
  questionCount: 8,
  invitedBy: by,
  answeredBy: answeredBy,
  revealed: revealed,
  createdAt: _now.subtract(Duration(days: daysAgo, hours: 2)),
);

class _Scene {
  const _Scene(
    this.page, {
    this.act,
    this.access = Access.paired,
    this.empty = false,
  });
  final Widget Function() page;
  final Future<void> Function(WidgetTester t)? act;
  final Access access;

  /// Nothing added yet: the empty states.
  final bool empty;
}

Widget _blank() => const Scaffold(body: SizedBox.expand());
BuildContext _context(WidgetTester t) => t.element(find.byType(Scaffold).first);

final _scenes = <String, _Scene>{
  'home': _Scene(() => const HomeScreen()),
  'home_unpaired': _Scene(
    () => const HomeScreen(),
    access: Access.signedIn,
    empty: true,
  ),
  'home_guest': _Scene(
    () => const HomeScreen(),
    access: Access.guest,
    empty: true,
  ),
  'together': _Scene(() => const TogetherScreen()),
  'together_new': _Scene(() => const TogetherScreen(), empty: true),
  'moments': _Scene(() => const MomentsScreen()),
  'moments_empty': _Scene(() => const MomentsScreen(), empty: true),
  'chat': _Scene(() => const ChatScreen()),
  'chat_empty': _Scene(() => const ChatScreen(), empty: true),
  'memories': _Scene(() => const MemoriesScreen()),
  'memories_guest': _Scene(
    () => const MemoriesScreen(),
    access: Access.guest,
    empty: true,
  ),
  'letters': _Scene(() => const LettersScreen()),
  'letters_empty': _Scene(() => const LettersScreen(), empty: true),
  'letter': _Scene(() => const LetterDetailScreen(letterId: 'l1')),
  'invite_message': _Scene(() => const InviteMessageScreen(letterId: 'l1')),
  'write_letter': _Scene(() => const WriteLetterScreen()),
  'albums': _Scene(() => const AlbumsScreen()),
  'album': _Scene(() => const AlbumDetailScreen(albumId: 'a1')),
  'album_empty': _Scene(
    () => const AlbumDetailScreen(albumId: 'a1'),
    empty: true,
  ),
  'timeline': _Scene(() => const TimelineScreen()),
  'milestone_editor': _Scene(
    _blank,
    act: (t) async {
      // not awaited: that would wait for the sheet to close
      showMilestoneEditor(
        _context(t),
        existing: Milestone(id: 'm1', title: 'First date', date: _now),
      );
    },
  ),
  'doodles': _Scene(() => const DoodlesScreen()),
  'doodle': _Scene(() => const DoodleScreen()),
  'quizzes': _Scene(() => const QuizHubScreen()),
  'quiz_play': _Scene(
    () => const QuizPlayScreen(sessionId: 'q1'),
    act: (t) async => t.tapAt(const Offset(195, 330)),
  ),
  'quiz_result': _Scene(() => const QuizResultScreen(sessionId: 'q3')),
  'bucket': _Scene(() => const BucketListScreen()),
  'bucket_empty': _Scene(() => const BucketListScreen(), empty: true),
  'bucket_editor': _Scene(
    _blank,
    act: (t) async {
      showBucketEditor(_context(t));
    },
  ),
  'mood_picker': _Scene(
    () => Consumer(
      builder: (context, ref, _) {
        ref.watch(myMoodProvider); // loaded, so the picker shows it as chosen
        return Scaffold(
          body: TextButton(
            onPressed: () => showMoodPicker(context, ref),
            child: const Text('open'),
          ),
        );
      },
    ),
    act: (t) async {
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      final chosen = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.selected == true,
      );
      if (chosen.evaluate().isNotEmpty) await t.ensureVisible(chosen.first);
    },
  ),
  'wrapped': _Scene(() => const WrappedScreen()),
  'wrapped_page': _Scene(
    () => const WrappedScreen(),
    act: (t) async => t.tapAt(const Offset(350, 500)),
  ),
  'settings': _Scene(() => const SettingsScreen()),
  'sign_in': _Scene(
    () => const SignInScreen(),
    access: Access.guest,
    empty: true,
  ),
  'onboarding': _Scene(
    () => const OnboardingScreen(utcOffset: Duration(hours: 6)),
    access: Access.signedIn,
    empty: true,
  ),
  'pairing': _Scene(
    () => const PairingScreen(),
    access: Access.signedIn,
    empty: true,
  ),
  'soft_banner': _Scene(
    _blank,
    act: (t) async => showSoftBanner(
      _context(t),
      icon: Icons.quiz_outlined,
      title: 'Sara sent you a quiz',
      subtitle: 'Deep talk: 8 questions',
      onTap: () {},
    ),
  ),
  'love_banner': _Scene(
    _blank,
    act: (t) async => showLoveBanner(_context(t), 'Sara is thinking of you'),
  ),
  // The app's tab bar, dialogs, snack bars, and the plain Material widgets in one place.
  'widgets': _Scene(
    () => Scaffold(
      bottomNavigationBar: NavigationBar(
        destinations: const [
          NavigationDestination(icon: Icon(Icons.favorite), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.chat_bubble), label: 'Chat'),
        ],
      ),
      body: Builder(
        builder: (context) => Column(
          children: [
            for (final s in [
              Theme.of(context).textTheme.bodySmall,
              Theme.of(context).textTheme.labelSmall,
              Theme.of(context).textTheme.bodyMedium,
            ])
              Text('Plain text', style: s),
            Text(
              "Couldn't save",
              style: TextStyle(
                fontSize: 14,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
            TextButton(onPressed: () {}, child: const Text('Text button')),
            OutlinedButton(onPressed: () {}, child: const Text('Outlined')),
            const ChoiceChip(label: Text('Chosen'), selected: true),
            const ChoiceChip(label: Text('Other'), selected: false),
            const ListTile(
              leading: Icon(Icons.lock_outline),
              title: Text('A setting'),
              subtitle: Text('What it does'),
            ),
          ],
        ),
      ),
    ),
    act: (t) async => ScaffoldMessenger.of(_context(t)).showSnackBar(
      SnackBar(
        content: const Text('Saved'),
        action: SnackBarAction(label: 'Undo', onPressed: () {}),
        duration: const Duration(minutes: 1),
      ),
    ),
  ),
};

void main() {
  setUpAll(() => loadFonts(icons: _out.isNotEmpty));

  for (final brightness in Brightness.values) {
    for (final MapEntry(key: name, value: scene) in _scenes.entries) {
      testWidgets('$name is readable in ${brightness.name} mode', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({});
        NetworkPhoto.testMode = true;
        addTearDown(() => NetworkPhoto.testMode = false);
        tester.view.physicalSize = const Size(780, 1688);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final problems = <String>{};
        final full = !scene.empty;
        final paired = scene.access == Access.paired;
        // Without a partner there is no partner's mood, so the app has the neutral look.
        for (final mood in <Mood?>[null, if (paired) ...Mood.values]) {
          final look = MoodTheme.forMood(mood);
          final key = GlobalKey();
          final games = FakeGames()..sessions.add(const []);
          final bucket = FakeBucket()
            ..items.add([
              if (full) ...[
                BucketItem(
                  id: 'b1',
                  title: 'See the northern lights',
                  category: BucketCategory.places,
                  note: 'In Norway, in winter',
                  createdBy: 'you',
                  createdAt: _now,
                ),
                BucketItem(
                  id: 'b2',
                  title: 'Cook together',
                  category: BucketCategory.places,
                  done: true,
                  doneAt: _now,
                  doneBy: 'me',
                  createdBy: 'me',
                  createdAt: _now,
                ),
              ],
            ]);
          final quizzes = FakeQuizzes()
            ..sessions.add([
              if (full) ...[
                _quiz('q1'),
                _quiz('q2', by: 'me', answeredBy: ['me']),
                _quiz('q3', answeredBy: ['me', 'you'], revealed: true),
                _quiz('q4', daysAgo: 5),
              ],
            ]);
          for (final (uid, pick) in [('me', 0), ('you', 1)]) {
            quizzes
                .answersFor('q3/$uid')
                .add(
                  QuizAnswersFor.of(uid, {
                    for (var i = 1; i <= 8; i++) 'q$i': i.isEven ? 0 : pick,
                  }),
                );
          }
          final chat = FakeChat();
          if (full) {
            chat
              ..seed('a', 'you', 10, text: 'good morning')
              ..seed('b', 'me', 70, text: 'morning you')
              ..seed('c', 'you', 86400, text: 'p', kind: ChatMessageKind.photo)
              ..seed('d', 'me', 86500, text: 'call me later?')
              ..seedMany(0)
              ..setServerState('you', ChatState(lastReadAt: _now));
          }
          AppUser user(String id, String first) => AppUser(
            id: id,
            displayName: first,
            coupleId: paired ? 'c1' : null,
            utcOffsetMinutes: 330,
            sleepStartMinutes: 23 * 60,
            sleepEndMinutes: 7 * 60,
            lastActiveAt: _now.subtract(const Duration(minutes: 12)),
            mood: mood?.key,
            moodUpdatedAt: _now.subtract(const Duration(hours: 2)),
            inviteCode: scene.access == Access.signedIn ? 'ABC234' : null,
            inviteExpiresAt: DateTime.now().add(const Duration(hours: 24)),
          );
          final moment = Moment(
            id: 'mo1',
            authorId: 'you',
            type: MomentType.video, // a photo would be fetched from the network
            storagePath: 'p',
            mediaUrl: _photo,
            caption: 'Sunset call',
            localDateKey: '2026-12-20',
            localMinutes: 600,
            reactions: const {'me': '❤️'},
            createdAt: _now.subtract(const Duration(hours: 3)),
          );
          final question = DailyQuestion(
            id: '2026-12-20',
            text: 'What made you smile today?',
            revealed: full,
            answeredBy: full ? const ['me', 'you'] : const [],
          );
          await tester.pumpWidget(
            ProviderScope(
              key: UniqueKey(),
              overrides: [
                accessProvider.overrideWith((ref) => scene.access),
                currentUidProvider.overrideWithValue(
                  scene.access == Access.guest ? null : 'me',
                ),
                currentCoupleIdProvider.overrideWithValue(paired ? 'c1' : null),
                partnerIdProvider.overrideWithValue(paired ? 'you' : null),
                currentUserProfileProvider.overrideWith(
                  (ref) => Stream.value(
                    scene.access == Access.guest ? null : user('me', 'Rakib'),
                  ),
                ),
                partnerProfileProvider.overrideWith(
                  (ref) => Stream.value(paired ? user('you', 'Sara') : null),
                ),
                currentCoupleProvider.overrideWith(
                  (ref) => Stream.value(
                    paired
                        ? Couple(
                            id: 'c1',
                            members: const ['me', 'you'],
                            relationshipStart: full
                                ? DateTime(2024, 1, 1)
                                : null,
                            nextVisitAt: full
                                ? _now.add(const Duration(days: 23))
                                : null,
                          )
                        : null,
                  ),
                ),
                clockProvider.overrideWith((ref) => Stream.value(_now)),
                analyticsProvider.overrideWithValue(
                  AppAnalytics((_, _) async {}),
                ),
                gameRepositoryProvider.overrideWithValue(games),
                bucketRepositoryProvider.overrideWithValue(bucket),
                quizRepositoryProvider.overrideWithValue(quizzes),
                chatRepositoryProvider.overrideWithValue(chat),
                lettersRepositoryProvider.overrideWithValue(_Letters()),
                inviteLetterProvider.overrideWithValue(null),
                lettersProvider.overrideWith(
                  (ref) => Stream.value([
                    if (full) ...[
                      Letter(
                        id: 'l1',
                        authorId: 'you',
                        recipientId: 'me',
                        title: 'Open when you miss me',
                        unlockType: UnlockType.mood,
                        status: LetterStatus.opened,
                        createdAt: _now,
                        openedAt: _now,
                      ),
                      Letter(
                        id: 'l2',
                        authorId: 'you',
                        recipientId: 'me',
                        title: 'For New Year',
                        unlockType: UnlockType.date,
                        unlockAt: DateTime(2027),
                        createdAt: _now,
                      ),
                      Letter(
                        id: 'l3',
                        authorId: 'me',
                        recipientId: 'you',
                        title: 'For your birthday',
                        unlockType: UnlockType.date,
                        unlockAt: DateTime(2027, 2),
                        createdAt: _now,
                      ),
                    ],
                  ]),
                ),
                latestPartnerMomentProvider.overrideWith(
                  (ref) => Stream.value(full ? moment : null),
                ),
                momentsFeedProvider.overrideWith(
                  (ref) => Stream.value([
                    if (full) ...[
                      moment,
                      moment.copyWith(id: 'mo2', authorId: 'me'),
                    ],
                  ]),
                ),
                todayQuestionProvider.overrideWith(
                  (ref) => Stream.value(question),
                ),
                myAnswerProvider.overrideWith(
                  (ref) => Stream.value(
                    full ? const Answer(id: 'me', text: 'Coffee') : null,
                  ),
                ),
                partnerAnswerProvider.overrideWith(
                  (ref) => Stream.value(
                    full ? const Answer(id: 'you', text: 'You did') : null,
                  ),
                ),
                albumsProvider.overrideWith(
                  (ref) => Stream.value(const [
                    Album(id: 'a1', name: 'Paris, summer 2026'),
                    Album(id: 'a2', name: 'Home'),
                  ]),
                ),
                albumCoverProvider.overrideWith(
                  (ref, id) => Stream.value(
                    id == 'a1'
                        ? const AlbumPhoto(
                            id: 'p1',
                            authorId: 'me',
                            mediaUrl: _photo,
                          )
                        : null,
                  ),
                ),
                albumPhotosProvider.overrideWith(
                  (ref, id) => Stream.value([
                    if (full)
                      for (var i = 0; i < 5; i++)
                        AlbumPhoto(id: 'p$i', authorId: 'me', mediaUrl: _photo),
                  ]),
                ),
                milestonesProvider.overrideWith(
                  (ref) => Stream.value([
                    if (full) ...[
                      Milestone(
                        id: 'm1',
                        title: 'First date',
                        date: DateTime(2024, 2, 14),
                        note: 'Coffee, rain, and two hours.',
                      ),
                      Milestone(
                        id: 'm2',
                        title: 'Met in Rome',
                        date: DateTime(2025, 6),
                        photoUrl: _photo,
                      ),
                    ],
                  ]),
                ),
                myDoodleProvider.overrideWith((ref) => Stream.value(null)),
                partnerDoodleProvider.overrideWith(
                  (ref) => Stream.value(
                    full
                        ? Doodle(
                            id: 'you',
                            authorId: 'you',
                            mediaUrl: _photo,
                            caption: 'us',
                            createdAt: _now,
                          )
                        : null,
                  ),
                ),
                wrappedProvider.overrideWith(
                  (ref) async => buildWrapped(
                    week: wrapWeekFor(_now),
                    myUid: 'me',
                    source: WrapSource(
                      questions: [
                        for (var d = 20; d >= 14; d--)
                          question.copyWith(id: '2026-12-$d'),
                      ],
                      moments: [moment],
                      games: const [],
                      drawScores: const {},
                      quizzesRevealed: 1,
                      milestonesAdded: 1,
                    ),
                  ),
                ),
              ],
              child: RepaintBoundary(
                key: key,
                child: MaterialApp.router(
                  debugShowCheckedModeBanner: false,
                  theme: AppTheme.build(brightness, look),
                  builder: (_, child) =>
                      AnimatedGradientBackground(child: child!),
                  routerConfig: GoRouter(
                    routes: [
                      GoRoute(path: '/', builder: (_, _) => scene.page()),
                    ],
                  ),
                ),
              ),
            ),
          );
          Future<void> settle(int ms) async {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 5)),
            );
            for (var i = 0; i < ms ~/ 350; i++) {
              await tester.pump(const Duration(milliseconds: 350));
            }
          }

          Future<void> measure(String part) => tester.runAsync(() async {
            final boundary =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final px = (await image.toByteData())!;
            for (final p in hardToRead(tester, px, image.width, image.height)) {
              problems.add('${look.label}$part: $p');
            }
            image.dispose();
            if (_out.isNotEmpty && (mood == null || mood == Mood.calm)) {
              final big = await boundary.toImage(pixelRatio: 1.2);
              final png = await big.toByteData(format: ui.ImageByteFormat.png);
              File('$_out/$name${part}_${brightness.name}_${look.label}.png')
                  .writeAsBytesSync(png!.buffer.asUint8List());
              big.dispose();
            }
          });

          await settle(4200);
          if (scene.act != null) {
            await scene.act!(tester);
            await settle(1400); // banners are still up
          }
          expect(
            find.text('Try again'),
            findsNothing,
            reason: 'this scene should load',
          );
          expect(
            find.byType(CircularProgressIndicator),
            findsNothing,
            reason: 'this scene should load',
          );
          await measure('');
          // The rest of a long page.
          final lists = find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          );
          for (var page = 2; page <= 4 && lists.evaluate().isNotEmpty; page++) {
            final at = tester.state<ScrollableState>(lists.first).position;
            if (at.pixels >= at.maxScrollExtent - 1) break;
            at.jumpTo((at.pixels + 600).clamp(0, at.maxScrollExtent));
            await settle(2100);
            await measure('_$page');
          }
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(minutes: 1));
        expect(problems, isEmpty, reason: problems.join('\n'));
      });
    }
  }
}
