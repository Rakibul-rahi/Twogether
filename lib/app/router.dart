import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/album/presentation/album_detail_screen.dart';
import '../features/album/presentation/albums_screen.dart';
import '../features/auth/application/auth_providers.dart';
import '../features/auth/presentation/sign_in_screen.dart';
import '../features/doodle/presentation/doodle_screen.dart';
import '../features/calls/presentation/call_screen.dart';
import '../features/chat/presentation/chat_screen.dart';
import '../features/doodle/presentation/doodles_screen.dart';
import '../features/memories/presentation/memories_screen.dart';
import '../features/onboarding/application/onboarding_providers.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/bucket/presentation/bucket_list_screen.dart';
import '../features/play/presentation/game_screen.dart';
import '../features/wrapped/presentation/wrapped_screen.dart';
import '../features/play/presentation/play_hub_screen.dart';
import '../features/quiz/presentation/quiz_hub_screen.dart';
import '../features/quiz/presentation/quiz_play_screen.dart';
import '../features/quiz/presentation/quiz_result_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/letters/presentation/invite_message_screen.dart';
import '../features/letters/presentation/letter_detail_screen.dart';
import '../features/letters/presentation/letters_screen.dart';
import '../features/letters/presentation/write_letter_screen.dart';
import '../features/moments/presentation/moments_screen.dart';
import '../features/pairing/presentation/pairing_screen.dart';
import '../features/profile/application/profile_providers.dart';
import '../features/settings/presentation/delete_account_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/timeline/presentation/timeline_screen.dart';
import '../features/together/presentation/together_screen.dart';
import 'app_shell.dart';
import 'router_hold.dart';
import 'splash_screen.dart';

abstract final class Routes {
  static const splash = '/splash';
  static const signIn = '/sign-in';
  static const signInExisting = '/sign-in?mode=login';
  static const pair = '/pair';
  static const welcome = '/welcome';
  static const home = '/home';
  static const moments = '/moments';
  static const chat = '/chat';
  static const memories = '/memories';
  static const together = '/together';
  static const letters = '/memories/letters';
  static const writeLetter = '/letters/new';
  static const settings = '/settings';
  static const deleteAccount = '/delete-account';
  static const albums = '/albums';
  static const timeline = '/timeline';
  static const doodle = '/doodle';
  static const doodles = '/memories/doodles';
  static const quizzes = '/quizzes';
  static const play = '/play';
  static const bucket = '/bucket';
  static const wrapped = '/wrapped';
  static String playGame(String id) => '/play/$id';
  static const call = '/call';
  static String quizPlay(String id) => '/quizzes/play/$id';
  static String quizResult(String id) => '/quizzes/result/$id';
  static String album(String id) => '/albums/$id';
  static String joined(String letterId) => '/joined/$letterId';
  static String letter(String id) => '/memories/letters/$id';
}

/// [path] if it is a path inside the app (starts with one slash), otherwise null. Guards the splash's
/// "continue to" so a crafted link can't send anyone elsewhere.
@visibleForTesting
String? safeInternalPath(String? path) =>
    path != null && path.startsWith('/') && !path.startsWith('//') && !path.contains('://') ? path : null;

/// Where an old path lives now (null if it is not an old path). Keeps saved links, widgets and
/// notifications from earlier versions working after the tab renames of Milestone 1.
String? legacyRoute(String location) {
  switch (location) {
    case '/our-day':
      return Routes.moments;
    case '/doodles':
      return Routes.doodles;
    case '/letters':
      return Routes.letters;
  }
  final letter = RegExp(r'^/letters/([^/]+)$').firstMatch(location);
  if (letter != null && letter.group(1) != 'new') return Routes.letter(letter.group(1)!);
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(authStateProvider, (_, _) => refresh.value++);
  ref.listen(currentUserProfileProvider, (_, _) => refresh.value++);
  ref.listen(onboardingProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: Routes.home,
    refreshListenable: refresh,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final moved = legacyRoute(loc);
      if (moved != null) return moved;
      if (ref.read(routerHoldProvider)) return null;
      final auth = ref.read(authStateProvider);
      // Hold the splash until we know who is signed in and whether they still have onboarding to do, so the
      // app never flashes Home (or asks for a permission) for someone who is about to be sent to onboarding.
      final settling = auth.isLoading || (auth.value != null && ref.read(onboardingProvider).isLoading);
      if (settling) {
        // Remember where we were going (a tapped notification, a link) so the splash can continue there.
        return loc == Routes.splash
            ? null
            : Uri(path: Routes.splash, queryParameters: {'from': state.uri.toString()}).toString();
      }
      if (loc == Routes.splash) return safeInternalPath(state.uri.queryParameters['from']) ?? Routes.home;

      // The tabs are open to everyone; only account and shared-space screens need sign-in.
      if (auth.value == null) {
        const guestOk = {
          Routes.home,
          Routes.moments,
          Routes.chat,
          Routes.memories,
          Routes.together,
          Routes.signIn,
        };
        return guestOk.contains(loc) ? null : Routes.home;
      }

      // A brand-new account goes through onboarding first; nothing else is reachable until it is done.
      final onboarding = ref.read(onboardingProvider).value == true;
      if (onboarding && loc != Routes.welcome) return Routes.welcome;
      if (!onboarding && loc == Routes.welcome) return Routes.home;

      // Signing in or up always lands on Home. Pairing is offered from there, not forced.
      if (loc == Routes.signIn) return Routes.home;

      final profile = ref.read(currentUserProfileProvider);
      if (profile.isLoading) return null;
      final paired = profile.value?.coupleId != null;
      if (paired && loc == Routes.pair) return Routes.home;
      if (!paired &&
          (loc.startsWith('${Routes.memories}/') ||
              loc.startsWith(Routes.albums) ||
              loc.startsWith(Routes.quizzes) ||
              loc.startsWith(Routes.play) ||
              loc == Routes.bucket ||
              loc == Routes.wrapped ||
              loc == Routes.call ||
              loc == Routes.timeline ||
              loc == Routes.doodle)) {
        return Routes.pair;
      }
      return null;
    },
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const _Splash()),
      GoRoute(
        path: Routes.signIn,
        builder: (_, state) => SignInScreen(
          startWithSignUp: state.uri.queryParameters['mode'] != 'login',
        ),
      ),
      GoRoute(path: Routes.pair, builder: (_, _) => const PairingScreen()),
      GoRoute(
        path: Routes.joined(':id'),
        builder: (_, state) =>
            InviteMessageScreen(letterId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.welcome,
        builder: (_, _) => const OnboardingScreen(),
      ),
      GoRoute(path: Routes.settings, builder: (_, _) => const SettingsScreen()),
      GoRoute(path: Routes.deleteAccount, builder: (_, _) => const DeleteAccountScreen()),
      GoRoute(
        path: Routes.albums,
        builder: (_, _) => const AlbumsScreen(),
        routes: [
          GoRoute(
            path: ':id',
            builder: (_, state) =>
                AlbumDetailScreen(albumId: state.pathParameters['id']!),
          ),
        ],
      ),
      GoRoute(path: Routes.timeline, builder: (_, _) => const TimelineScreen()),
      GoRoute(path: Routes.doodle, builder: (_, _) => const DoodleScreen()),
      GoRoute(
        path: Routes.call,
        pageBuilder: (_, state) => MaterialPage(
          key: state.pageKey,
          fullscreenDialog: true,
          child: const CallScreen(),
        ),
      ),
      GoRoute(
        path: Routes.quizzes,
        builder: (_, _) => const QuizHubScreen(),
        routes: [
          GoRoute(
            path: 'play/:id',
            builder: (_, state) =>
                QuizPlayScreen(sessionId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: 'result/:id',
            builder: (_, state) =>
                QuizResultScreen(sessionId: state.pathParameters['id']!),
          ),
        ],
      ),
      GoRoute(
        path: Routes.wrapped,
        builder: (_, _) => const WrappedScreen(),
      ),
      GoRoute(
        path: Routes.bucket,
        builder: (_, _) => const BucketListScreen(),
      ),
      GoRoute(
        path: Routes.play,
        builder: (_, _) => const PlayHubScreen(),
        routes: [
          GoRoute(
            path: ':id',
            builder: (_, state) =>
                GameScreen(sessionId: state.pathParameters['id']!),
          ),
        ],
      ),
      GoRoute(
        path: Routes.writeLetter,
        builder: (_, _) => const WriteLetterScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.moments,
                builder: (_, _) => const MomentsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.chat, builder: (_, _) => const ChatScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.memories,
                builder: (_, _) => const MemoriesScreen(),
                routes: [
                  GoRoute(
                    path: 'letters',
                    builder: (_, _) => const LettersScreen(),
                    routes: [
                      GoRoute(
                        path: ':id',
                        builder: (_, state) => LetterDetailScreen(
                          letterId: state.pathParameters['id']!,
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'doodles',
                    builder: (_, _) => const DoodlesScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.together,
                builder: (_, _) => const TogetherScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

/// Shown while the sign-in state loads: continues the native launch screen (night violet, glowing heart).
class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => const SplashScreen();
}
