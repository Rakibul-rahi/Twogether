import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/analytics/analytics.dart';
import '../core/notifications/love_alert.dart';
import '../core/utils/clock.dart';
import '../core/widgets/soft_banner.dart';
import '../core/notifications/push_service.dart';
import '../features/couple/application/couple_providers.dart';
import '../features/love/application/love_providers.dart';
import '../features/love/presentation/love_banner.dart';
import '../features/calls/application/call_controller.dart';
import '../features/calls/application/call_games.dart';
import '../features/calls/application/native_call_bridge.dart';
import '../features/calls/presentation/call_actions.dart';
import '../features/chat/application/chat_providers.dart';
import '../features/chat/domain/chat_announce.dart';
import '../features/chat/domain/chat_unread.dart';
import '../features/play/application/game_providers.dart';
import '../features/play/domain/game_logic.dart';
import '../features/quiz/application/quiz_providers.dart';
import '../features/quiz/presentation/widgets/quiz_invite_banner.dart';
import '../features/home_widget/home_widget_sync.dart';
import '../features/profile/application/profile_providers.dart';
import 'notification_routing.dart';
import 'router.dart';

/// Bottom navigation: Home · Moments · Chat · Memories · Together.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  /// Where the Chat tab is in the bar.
  static const _chatIndex = 2;

  /// Fixed names for analytics, in tab order. Never user content.
  static const _screenNames = [
    'home',
    'moments',
    'chat',
    'memories',
    'together',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Long-lived side effects that should run while the user is signed in and paired.
    ref.watch(pushSetupProvider);
    ref.watch(presenceHeartbeatProvider);
    ref.watch(homeWidgetSyncProvider);
    ref.watch(notificationRoutingProvider);
    // Calls: a call ringing for me shows while the app is open, and the call screen opens for every call.
    ref.watch(incomingCallWatcherProvider);
    ref.watch(callNavigationProvider);
    ref.watch(callNativeBridgeProvider);
    // Banners name the partner: keep their first name loaded (rebuilds only if the name itself changes).
    ref.watch(partnerProfileProvider.select((p) => p.value?.firstName));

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

    // A game invite from the partner while the app is open: the same soft banner, same first-load rule.
    ref.listen(gameSessionsProvider, (prev, next) {
      final uid = ref.read(currentUidProvider);
      if (uid == null || prev == null || !prev.hasValue || !next.hasValue) {
        return;
      }
      final now = ref.read(clockProvider).value ?? DateTime.now();
      final fresh = newGames(
        openGameInvitesFor(uid, prev.requireValue, now),
        openGameInvitesFor(uid, next.requireValue, now),
      );
      if (fresh.isEmpty) return;
      final name =
          ref.read(partnerProfileProvider).value?.firstName ?? 'Your partner';
      final invite = fresh.first;
      showQuizInviteBanner(
        context,
        title: '$name wants to play',
        subtitle: invite.kind.title,
        game: true,
        onTap: () => ref.read(gameOpenerProvider)(
          invite.id,
          () => context.push(Routes.playGame(invite.id)),
        ),
      );
    });

    // A chat message from the partner while the app is open and Chat is not the tab on screen: a soft banner.
    // The first load, muted chat, and messages that are not new (older ones refilling the page) are skipped.
    ref.listen(chatHeadProvider, (prev, next) {
      final uid = ref.read(currentUidProvider);
      if (uid == null || prev == null || !prev.hasValue || !next.hasValue) {
        return;
      }
      if (shell.currentIndex == _chatIndex || ref.read(chatMutedProvider)) {
        return;
      }
      final fresh = newIncomingMessages(
        prev.requireValue,
        next.requireValue,
        myUid: uid,
        now: DateTime.now(),
      );
      if (fresh.isEmpty) return;
      final name =
          ref.read(partnerProfileProvider).value?.firstName ?? 'Your partner';
      showSoftBanner(
        context,
        icon: Icons.chat_bubble_rounded,
        title: fresh.length == 1 ? name : '$name sent ${fresh.length} messages',
        subtitle: chatPreview(fresh.first),
        onTap: () => context.go(Routes.chat),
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

    // The unread badge on the Chat tab. It is hidden while Chat is the tab on screen (reading clears it anyway).
    final unread = ref.watch(chatUnreadProvider);
    final unreadOnTab = shell.currentIndex == _chatIndex
        ? ChatUnread.none
        : unread;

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
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.favorite_border),
            selectedIcon: Icon(Icons.favorite),
            label: 'Home',
          ),
          const NavigationDestination(
            icon: Icon(Icons.photo_library_outlined),
            selectedIcon: Icon(Icons.photo_library),
            label: 'Moments',
          ),
          NavigationDestination(
            icon: _ChatTabIcon(Icons.chat_bubble_outline, unread: unreadOnTab),
            selectedIcon: _ChatTabIcon(Icons.chat_bubble, unread: unreadOnTab),
            label: 'Chat',
          ),
          const NavigationDestination(
            icon: Icon(Icons.auto_stories_outlined),
            selectedIcon: Icon(Icons.auto_stories),
            label: 'Memories',
          ),
          const NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Together',
          ),
        ],
      ),
    );
  }
}

/// The Chat tab's icon with a small count on it when there are unread messages ("30+" when the page is full of them).
class _ChatTabIcon extends StatelessWidget {
  const _ChatTabIcon(this.icon, {required this.unread});

  final IconData icon;
  final ChatUnread unread;

  @override
  Widget build(BuildContext context) => Semantics(
    label: unread.hasUnread ? 'Chat, ${unread.label} unread messages' : null,
    child: Badge(
      isLabelVisible: unread.hasUnread,
      label: Text(unread.label),
      child: Icon(icon),
    ),
  );
}
