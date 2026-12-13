import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/album/presentation/album_detail_screen.dart';
import '../features/album/presentation/albums_screen.dart';
import '../features/auth/application/auth_providers.dart';
import '../features/auth/presentation/sign_in_screen.dart';
import '../features/doodle/presentation/doodle_screen.dart';
import '../features/doodle/presentation/doodles_screen.dart';
import '../features/quiz/presentation/quiz_hub_screen.dart';
import '../features/quiz/presentation/quiz_play_screen.dart';
import '../features/quiz/presentation/quiz_result_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/letters/presentation/letter_detail_screen.dart';
import '../features/letters/presentation/letters_screen.dart';
import '../features/letters/presentation/write_letter_screen.dart';
import '../features/moments/presentation/our_day_screen.dart';
import '../features/pairing/presentation/pairing_screen.dart';
import '../features/profile/application/profile_providers.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/timeline/presentation/timeline_screen.dart';
import '../features/together/presentation/together_screen.dart';
import 'app_shell.dart';

abstract final class Routes {
  static const splash = '/splash';
  static const signIn = '/sign-in';
  static const signInExisting = '/sign-in?mode=login';
  static const pair = '/pair';
  static const home = '/home';
  static const ourDay = '/our-day';
  static const together = '/together';
  static const letters = '/letters';
  static const writeLetter = '/letters/new';
  static const settings = '/settings';
  static const albums = '/albums';
  static const timeline = '/timeline';
  static const doodle = '/doodle';
  static const doodles = '/doodles';
  static const quizzes = '/quizzes';
  static String quizPlay(String id) => '/quizzes/play/$id';
  static String quizResult(String id) => '/quizzes/result/$id';
  static String album(String id) => '/albums/$id';
  static String letter(String id) => '/letters/$id';
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(authStateProvider, (_, _) => refresh.value++);
  ref.listen(currentUserProfileProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: Routes.home,
    refreshListenable: refresh,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final auth = ref.read(authStateProvider);
      if (auth.isLoading) return loc == Routes.splash ? null : Routes.splash;
      if (loc == Routes.splash) return Routes.home;

      // The tabs are open to everyone; only account and shared-space screens need sign-in.
      if (auth.value == null) {
        const guestOk = {
          Routes.home,
          Routes.ourDay,
          Routes.together,
          Routes.doodles,
          Routes.letters,
          Routes.signIn,
        };
        return guestOk.contains(loc) ? null : Routes.home;
      }

      // Signing in or up always lands on Home. Pairing is offered from there, not forced.
      if (loc == Routes.signIn) return Routes.home;

      final profile = ref.read(currentUserProfileProvider);
      if (profile.isLoading) return null;
      final paired = profile.value?.coupleId != null;
      if (paired && loc == Routes.pair) return Routes.home;
      if (!paired &&
          (loc.startsWith('${Routes.letters}/') ||
              loc.startsWith(Routes.albums) ||
              loc.startsWith(Routes.quizzes) ||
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
      GoRoute(path: Routes.settings, builder: (_, _) => const SettingsScreen()),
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
                path: Routes.ourDay,
                builder: (_, _) => const OurDayScreen(),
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
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.doodles,
                builder: (_, _) => const DoodlesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.letters,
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
            ],
          ),
        ],
      ),
    ],
  );
});

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}
