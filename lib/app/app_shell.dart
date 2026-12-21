import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/analytics/analytics.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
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
import '../core/widgets/adaptive.dart';
import 'notification_routing.dart';
import 'router.dart';

/// Bottom navigation: Home · Moments · Chat · Memories · Together.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  /// From this width (tablets, unfolded phones) the tabs are at the side.
  static const _railFrom = 600.0;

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

    // Love from the partner while the app is open: heartbeat + sound (unless turned off in Settings), and a
    // banner for 5 seconds.
    ref.listen(incomingTapProvider, (_, next) {
      if (!next.hasValue) return;
      final name =
          ref.read(partnerProfileProvider).value?.firstName ?? 'Your partner';
      if (ref.read(loveAlertEnabledProvider).value ?? true) playLoveAlert();
      showLoveBanner(context, ref.read(loveMessagesProvider).next(name));
    });

    // The unread badge on the Chat tab. It is hidden while Chat is the tab on screen (reading clears it anyway).
    final unread = ref.watch(chatUnreadProvider);
    final unreadOnTab = shell.currentIndex == _chatIndex
        ? ChatUnread.none
        : unread;

    void select(int i) {
      if (i != shell.currentIndex) {
        ref.read(analyticsProvider).screen(_screenNames[i]);
      }
      shell.goBranch(i, initialLocation: i == shell.currentIndex);
    }

    final destinations = [
      NavigationDestination(
        icon: const Icon(Icons.favorite_border),
        selectedIcon: const _Picked(Icon(Icons.favorite)),
        label: 'Home',
      ),
      NavigationDestination(
        icon: const Icon(Icons.photo_library_outlined),
        selectedIcon: const _Picked(Icon(Icons.photo_library)),
        label: 'Moments',
      ),
      NavigationDestination(
        icon: _ChatTabIcon(Icons.chat_bubble_outline, unread: unreadOnTab),
        selectedIcon: _Picked(
          _ChatTabIcon(Icons.chat_bubble, unread: unreadOnTab),
        ),
        label: 'Chat',
      ),
      NavigationDestination(
        icon: const Icon(Icons.auto_stories_outlined),
        selectedIcon: const _Picked(Icon(Icons.auto_stories)),
        label: 'Memories',
      ),
      NavigationDestination(
        icon: const Icon(Icons.people_outline),
        selectedIcon: const _Picked(Icon(Icons.people)),
        label: 'Together',
      ),
    ];

    final width = MediaQuery.sizeOf(context).width;
    final rail = width >= _railFrom || isShortLandscape(context);
    return Scaffold(
      // The same tree either way, so turning the phone never loses a tab's state.
      body: Row(
        children: [
          if (rail)
            _Rail(
              selected: shell.currentIndex,
              onSelected: select,
              destinations: destinations,
            ),
          Expanded(
            key: const ValueKey('tab'),
            // This Scaffold's own MediaQuery: it already made room for the keyboard, the page must not again.
            child: Builder(
              builder: (context) => MediaQuery.removePadding(
                context: context,
                // The rail is already clear of the notch.
                removeLeft: rail,
                child: shell,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: rail
          ? null
          : MediaQuery.withClampedTextScaling(
              // A fifth of the bar each: as big as still fits "Memories" on one line.
              maxScaleFactor: ((width - 2 * _FloatingBar.inset) / 330).clamp(
                1,
                1.3,
              ),
              child: _FloatingBar(
                child: NavigationBar(
                  selectedIndex: shell.currentIndex,
                  onDestinationSelected: select,
                  destinations: destinations,
                ),
              ),
            ),
    );
  }
}

/// The tab bar as a floating card: inset from the edges, rounded, a hairline and a soft shadow. Solid rather than
/// frosted: a full-width blur over scrolling lists costs too much on low-end phones.
class _FloatingBar extends StatelessWidget {
  const _FloatingBar({required this.child});

  final Widget child;

  /// From the screen's sides: small, so five tabs keep their room on a small phone.
  static const inset = AppSpacing.xs;

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    final shape = BorderRadius.circular(AppRadius.card);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: inset),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: shape,
            boxShadow: AppShadows.soft(b),
          ),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: shape,
              border: Border.all(
                color: b == Brightness.dark
                    ? AppColors.darkLineStrong
                    : AppColors.lightLine,
              ),
            ),
            child: ClipRRect(
              borderRadius: shape,
              // The SafeArea above already keeps it clear of the system bar.
              child: MediaQuery.removePadding(
                context: context,
                removeBottom: true,
                removeLeft: true,
                removeRight: true,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The tabs at the side: on tablets, and on a phone on its side, where a bar would take a quarter of the height.
class _Rail extends StatelessWidget {
  const _Rail({
    required this.selected,
    required this.onSelected,
    required this.destinations,
  });

  final int selected;
  final ValueChanged<int> onSelected;
  final List<NavigationDestination> destinations;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.2,
    child: NavigationRail(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      indicatorColor: Theme.of(context).colorScheme.secondaryContainer,
      // All five tabs in view: on the lowest screens there is no height for their names.
      labelType: MediaQuery.sizeOf(context).height < 400
          ? NavigationRailLabelType.none
          : NavigationRailLabelType.all,
      groupAlignment: isShortLandscape(context) ? -1 : 0,
      scrollable: true,
      selectedIndex: selected,
      onDestinationSelected: onSelected,
      destinations: [
        for (final d in destinations)
          NavigationRailDestination(
            icon: d.icon,
            selectedIcon: d.selectedIcon,
            label: Text(d.label),
          ),
      ],
    ),
  );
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

/// The picked tab's icon, with the small accent dot above it.
class _Picked extends StatelessWidget {
  const _Picked(this.icon);

  final Widget icon;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.center,
    children: [
      icon,
      Positioned(
        top: -6,
        child: Container(
          width: 4,
          height: 4,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary,
            shape: BoxShape.circle,
          ),
        ),
      ),
    ],
  );
}
