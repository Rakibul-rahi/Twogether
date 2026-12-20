// The app's screens with made-up data, for the tests that look at every one of them (contrast, layout).

import 'package:couple/core/widgets/network_photo.dart';
import 'package:couple/core/widgets/adaptive.dart';
import 'package:couple/app/app_shell.dart';
import 'package:couple/app/notification_routing.dart';
import 'package:couple/core/notifications/push_service.dart';
import 'package:couple/features/calls/application/call_controller.dart';
import 'package:couple/features/calls/application/native_call_bridge.dart';
import 'package:couple/features/calls/presentation/call_actions.dart';
import 'package:couple/features/home_widget/home_widget_sync.dart';
import 'package:couple/features/quiz/presentation/widgets/quiz_option_tile.dart';
import 'package:couple/core/analytics/analytics.dart';
import 'package:couple/core/theme/app_theme.dart';
import 'package:couple/core/theme/mood_theme.dart';
import 'package:couple/core/utils/clock.dart';
import 'package:couple/core/widgets/access_gate.dart';
import 'package:couple/core/widgets/animated_gradient_background.dart';
import 'package:couple/core/widgets/soft_banner.dart';
import 'package:couple/features/album/application/album_providers.dart';
import 'package:couple/features/auth/application/auth_providers.dart';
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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../bucket/bucket_fakes.dart';
import '../chat/chat_fakes.dart';
import '../layout_helper.dart' show longTitle, reach;
import '../play/game_fakes.dart';
import '../quiz/quiz_fakes.dart' show FakeQuizzes, QuizAnswersFor;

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

class AppScene {
  const AppScene(
    this.page, {
    this.act,
    this.access = Access.paired,
    this.empty = false,
    this.emailVerified = true,
  });
  final Widget Function() page;
  final Future<void> Function(WidgetTester t)? act;
  final Access access;

  /// Nothing added yet: the empty states.
  final bool empty;
  final bool emailVerified;
}

Widget blankPage() => const Scaffold(body: SizedBox.expand());
BuildContext pageContext(WidgetTester t) =>
    t.element(find.byType(Scaffold).first);

final appScenes = <String, AppScene>{
  'home': AppScene(() => const HomeScreen()),
  'home_unpaired': AppScene(
    () => const HomeScreen(),
    access: Access.signedIn,
    empty: true,
  ),
  'home_guest': AppScene(
    () => const HomeScreen(),
    access: Access.guest,
    empty: true,
  ),
  'together': AppScene(() => const TogetherScreen()),
  'together_new': AppScene(() => const TogetherScreen(), empty: true),
  'moments': AppScene(() => const MomentsScreen()),
  'moments_empty': AppScene(() => const MomentsScreen(), empty: true),
  'chat': AppScene(() => const ChatScreen()),
  'chat_empty': AppScene(() => const ChatScreen(), empty: true),
  'memories': AppScene(() => const MemoriesScreen()),
  'memories_guest': AppScene(
    () => const MemoriesScreen(),
    access: Access.guest,
    empty: true,
  ),
  'letters': AppScene(() => const LettersScreen()),
  'letters_empty': AppScene(() => const LettersScreen(), empty: true),
  'letter': AppScene(() => const LetterDetailScreen(letterId: 'l1')),
  'invite_message': AppScene(() => const InviteMessageScreen(letterId: 'l1')),
  'write_letter': AppScene(() => const WriteLetterScreen()),
  'albums': AppScene(() => const AlbumsScreen()),
  'album': AppScene(() => const AlbumDetailScreen(albumId: 'a1')),
  'album_empty': AppScene(
    () => const AlbumDetailScreen(albumId: 'a1'),
    empty: true,
  ),
  'timeline': AppScene(() => const TimelineScreen()),
  'milestone_editor': AppScene(
    blankPage,
    act: (t) async {
      // not awaited: that would wait for the sheet to close
      showMilestoneEditor(
        pageContext(t),
        existing: Milestone(id: 'm1', title: 'First date', date: _now),
      );
    },
  ),
  'doodles': AppScene(() => const DoodlesScreen()),
  'doodle': AppScene(() => const DoodleScreen()),
  'quizzes': AppScene(() => const QuizHubScreen()),
  'quiz_play': AppScene(
    () => const QuizPlayScreen(sessionId: 'q1'),
    act: (t) async {
      await t.tap(await reach(t, find.byType(QuizOptionTile)));
    },
  ),
  'quiz_result': AppScene(() => const QuizResultScreen(sessionId: 'q3')),
  'bucket': AppScene(() => const BucketListScreen()),
  'bucket_empty': AppScene(() => const BucketListScreen(), empty: true),
  'bucket_editor': AppScene(
    blankPage,
    act: (t) async {
      showBucketEditor(pageContext(t));
    },
  ),
  'mood_picker': AppScene(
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
  'wrapped': AppScene(() => const WrappedScreen()),
  'wrapped_page': AppScene(
    () => const WrappedScreen(),
    act: (t) async => t.tap(find.text('Next')),
  ),
  'settings': AppScene(() => const SettingsScreen()),
  'sign_in': AppScene(
    () => const SignInScreen(),
    access: Access.guest,
    empty: true,
  ),
  'onboarding': AppScene(
    () => const OnboardingScreen(utcOffset: Duration(hours: 6)),
    access: Access.signedIn,
    empty: true,
  ),
  'pairing_unverified': AppScene(
    () => const PairingScreen(),
    access: Access.signedIn,
    empty: true,
    emailVerified: false,
  ),
  'pairing': AppScene(
    () => const PairingScreen(),
    access: Access.signedIn,
    empty: true,
  ),
  'soft_banner': AppScene(
    blankPage,
    act: (t) async => showSoftBanner(
      pageContext(t),
      icon: Icons.quiz_outlined,
      title: 'Sara sent you a quiz',
      subtitle: 'Deep talk: 8 questions',
      onTap: () {},
    ),
  ),
  'love_banner': AppScene(
    blankPage,
    act: (t) async => showLoveBanner(pageContext(t), 'Sara is thinking of you'),
  ),
  // The app's tab bar, dialogs, snack bars, and the plain Material widgets in one place.
  'widgets': AppScene(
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
    act: (t) async => ScaffoldMessenger.of(pageContext(t)).showSnackBar(
      SnackBar(
        content: const Text('Saved'),
        action: SnackBarAction(label: 'Undo', onPressed: () {}),
        duration: const Duration(minutes: 1),
      ),
    ),
  ),
};

/// Puts [scene] on screen, as it is in the app: under [mood]'s theme with its background behind it.
Future<GlobalKey> pumpAppScene(
  WidgetTester tester,
  AppScene scene, {
  Brightness brightness = Brightness.light,
  Mood? mood,
  String me = 'Rakib',
  String partner = 'Sara',
  bool long = false, // long titles and captions
  bool tabs =
      false, // the five main pages above the app's tab bar, as in the app
}) async {
  String say(String s) => long ? '$s$longTitle' : s;
  final full = !scene.empty;
  final paired = scene.access == Access.paired;
  final look = MoodTheme.forMood(mood);
  final key = GlobalKey();
  final games = FakeGames()..sessions.add(const []);
  final bucket = FakeBucket()
    ..items.add([
      if (full) ...[
        BucketItem(
          id: 'b1',
          title: say('See the northern lights'),
          category: BucketCategory.places,
          note: say('In Norway, in winter'),
          createdBy: 'you',
          createdAt: _now,
        ),
        BucketItem(
          id: 'b2',
          title: say('Cook together'),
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
    // Only where nothing is fetched from the network.
    photoUrl: NetworkPhoto.testMode ? _photo : null,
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
    caption: say('Sunset call'),
    localDateKey: '2026-12-20',
    localMinutes: 600,
    reactions: const {'me': '❤️'},
    createdAt: _now.subtract(const Duration(hours: 3)),
  );
  final question = DailyQuestion(
    id: '2026-12-20',
    text: say('What made you smile today?'),
    revealed: full,
    answeredBy: full ? const ['me', 'you'] : const [],
  );
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        accessProvider.overrideWith((ref) => scene.access),
        if (tabs) ...[
          pushSetupProvider.overrideWith((ref) {}),
          presenceHeartbeatProvider.overrideWith((ref) {}),
          homeWidgetSyncProvider.overrideWith((ref) {}),
          notificationRoutingProvider.overrideWith((ref) {}),
          callNativeBridgeProvider.overrideWith((ref) {}),
          incomingCallWatcherProvider.overrideWith((ref) {}),
          callNavigationProvider.overrideWith((ref) {}),
        ],
        authStateProvider.overrideWith((ref) => Stream.value(null)),
        emailVerifiedProvider.overrideWith((ref) async => scene.emailVerified),
        currentUidProvider.overrideWithValue(
          scene.access == Access.guest ? null : 'me',
        ),
        currentCoupleIdProvider.overrideWithValue(paired ? 'c1' : null),
        partnerIdProvider.overrideWithValue(paired ? 'you' : null),
        currentUserProfileProvider.overrideWith(
          (ref) => Stream.value(
            scene.access == Access.guest ? null : user('me', me),
          ),
        ),
        partnerProfileProvider.overrideWith(
          (ref) => Stream.value(paired ? user('you', partner) : null),
        ),
        currentCoupleProvider.overrideWith(
          (ref) => Stream.value(
            paired
                ? Couple(
                    id: 'c1',
                    members: const ['me', 'you'],
                    relationshipStart: full ? DateTime(2024, 1, 1) : null,
                    nextVisitAt: full
                        ? _now.add(const Duration(days: 23))
                        : null,
                  )
                : null,
          ),
        ),
        clockProvider.overrideWith((ref) => Stream.value(_now)),
        analyticsProvider.overrideWithValue(AppAnalytics((_, _) async {})),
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
                title: say('Open when you miss me'),
                unlockType: UnlockType.mood,
                status: LetterStatus.opened,
                createdAt: _now,
                openedAt: _now,
              ),
              Letter(
                id: 'l2',
                authorId: 'you',
                recipientId: 'me',
                title: say('For New Year'),
                unlockType: UnlockType.date,
                unlockAt: DateTime(2027),
                createdAt: _now,
              ),
              Letter(
                id: 'l3',
                authorId: 'me',
                recipientId: 'you',
                title: say('For your birthday'),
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
            if (full) ...[moment, moment.copyWith(id: 'mo2', authorId: 'me')],
          ]),
        ),
        todayQuestionProvider.overrideWith((ref) => Stream.value(question)),
        myAnswerProvider.overrideWith(
          (ref) =>
              Stream.value(full ? Answer(id: 'me', text: say('Coffee')) : null),
        ),
        partnerAnswerProvider.overrideWith(
          (ref) => Stream.value(
            full ? Answer(id: 'you', text: say('You did')) : null,
          ),
        ),
        albumsProvider.overrideWith(
          (ref) => Stream.value([
            Album(id: 'a1', name: say('Paris, summer 2026')),
            Album(id: 'a2', name: 'Home'),
          ]),
        ),
        albumCoverProvider.overrideWith(
          (ref, id) => Stream.value(
            id == 'a1'
                ? const AlbumPhoto(id: 'p1', authorId: 'me', mediaUrl: _photo)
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
                title: say('First date'),
                date: DateTime(2024, 2, 14),
                note: say('Coffee, rain, and two hours.'),
              ),
              Milestone(
                id: 'm2',
                title: say('Met in Rome'),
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
              GentleTextScale(child: AnimatedGradientBackground(child: child!)),
          routerConfig: GoRouter(
            routes: [
              if (!tabs)
                GoRoute(path: '/', builder: (_, _) => scene.page())
              else
                StatefulShellRoute.indexedStack(
                  builder: (_, _, shell) => AppShell(shell: shell),
                  branches: [
                    for (final i in [0, 1, 2, 3, 4])
                      StatefulShellBranch(
                        routes: [
                          GoRoute(
                            path: i == 0 ? '/' : '/$i',
                            builder: (_, _) => scene.page(),
                          ),
                        ],
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    ),
  );
  return key;
}
