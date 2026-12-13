import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/analytics/analytics.dart';
import '../core/notifications/love_alert.dart';
import '../core/utils/clock.dart';
import '../core/notifications/push_service.dart';
import '../features/couple/application/couple_providers.dart';
import '../features/love/application/love_providers.dart';
import '../features/love/presentation/love_banner.dart';
import '../features/quiz/application/quiz_providers.dart';
import '../features/quiz/presentation/widgets/quiz_invite_banner.dart';
import '../features/home_widget/home_widget_sync.dart';
import '../features/profile/application/profile_providers.dart';
import 'router.dart';

/// Bottom navigation: Home · Our Day · Together · Doodles · Letters.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  /// Fixed names for analytics, in tab order. Never user content.
  static const _screenNames = [
    'home',
    'our_day',
    'together',
    'doodles',
    'letters',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Long-lived side effects that should run while the user is signed in and paired.
    ref.watch(pushSetupProvider);
    ref.watch(presenceHeartbeatProvider);
    ref.watch(homeWidgetSyncProvider);

    // A quiz invite from the partner while the app is open: a soft banner. The first load is skipped so
    // invites that were already waiting don't pop up every time the app starts.
    ref.listen(quizSessionsProvider, (prev, next) {
      final uid = ref.read(currentUidProvider);
      if (uid == null || prev == null || !prev.hasValue || !next.hasValue) {
        return;
      }
      final now = ref.read(clockProvider).value ?? DateTime.now();
      final fresh = newInvites(
        openInvitesFor(uid, prev.requireValue, now),
        openInvitesFor(uid, next.requireValue, now),
      );
      if (fresh.isEmpty) return;
      final name =
          ref.read(partnerProfileProvider).value?.firstName ?? 'Your partner';
      final invite = fresh.first;
      showQuizInviteBanner(
        context,
        title: '$name sent you a quiz',
        subtitle: invite.quizTitle,
        onTap: () => context.push(Routes.quizPlay(invite.id)),
      );
    });

    // Love from the partner while the app is open: heartbeat + sound, and a banner for 5 seconds.
    ref.listen(incomingTapProvider, (_, next) {
      if (!next.hasValue) return;
      final name =
          ref.read(partnerProfileProvider).value?.firstName ?? 'Your partner';
      playLoveAlert();
      showLoveBanner(context, ref.read(loveMessagesProvider).next(name));
    });

    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) {
          if (i != shell.currentIndex) {
            ref.read(analyticsProvider).screen(_screenNames[i]);
          }
          shell.goBranch(i, initialLocation: i == shell.currentIndex);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.favorite_border),
            selectedIcon: Icon(Icons.favorite),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.view_agenda_outlined),
            selectedIcon: Icon(Icons.view_agenda),
            label: 'Our Day',
          ),
          NavigationDestination(
            icon: Icon(Icons.forum_outlined),
            selectedIcon: Icon(Icons.forum),
            label: 'Together',
          ),
          NavigationDestination(
            icon: Icon(Icons.draw_outlined),
            selectedIcon: Icon(Icons.draw),
            label: 'Doodles',
          ),
          NavigationDestination(
            icon: Icon(Icons.mail_outline),
            selectedIcon: Icon(Icons.mail),
            label: 'Letters',
          ),
        ],
      ),
    );
  }
}
