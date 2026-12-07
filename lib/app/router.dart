import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/application/auth_providers.dart';
import '../features/auth/presentation/sign_in_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/letters/presentation/letter_detail_screen.dart';
import '../features/letters/presentation/letters_screen.dart';
import '../features/letters/presentation/write_letter_screen.dart';
import '../features/moments/presentation/our_day_screen.dart';
import '../features/pairing/presentation/pairing_screen.dart';
import '../features/profile/application/profile_providers.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/together/presentation/together_screen.dart';
import 'app_shell.dart';

abstract final class Routes {
  static const splash = '/splash';
  static const signIn = '/sign-in';
  static const pair = '/pair';
  static const home = '/home';
  static const ourDay = '/our-day';
  static const together = '/together';
  static const letters = '/letters';
  static const writeLetter = '/letters/new';
  static const settings = '/settings';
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
      if (auth.isLoading) return Routes.splash;

      final user = auth.value;
      if (user == null) return loc == Routes.signIn ? null : Routes.signIn;

      final profile = ref.read(currentUserProfileProvider);
      if (profile.isLoading) return Routes.splash;

      final paired = profile.value?.coupleId != null;
      if (!paired) return loc == Routes.pair ? null : Routes.pair;

      if (loc == Routes.splash || loc == Routes.signIn || loc == Routes.pair) return Routes.home;
      return null;
    },
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const _Splash()),
      GoRoute(path: Routes.signIn, builder: (_, _) => const SignInScreen()),
      GoRoute(path: Routes.pair, builder: (_, _) => const PairingScreen()),
      GoRoute(path: Routes.settings, builder: (_, _) => const SettingsScreen()),
      GoRoute(path: Routes.writeLetter, builder: (_, _) => const WriteLetterScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.ourDay, builder: (_, _) => const OurDayScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.together, builder: (_, _) => const TogetherScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.letters,
              builder: (_, _) => const LettersScreen(),
              routes: [
                GoRoute(
                  path: ':id',
                  builder: (_, state) => LetterDetailScreen(letterId: state.pathParameters['id']!),
                ),
              ],
            ),
          ]),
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
