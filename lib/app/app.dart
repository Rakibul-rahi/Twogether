import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config/app_env.dart';
import '../core/notifications/moment_reminders.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/animated_gradient_background.dart';
import '../core/widgets/keyboard_gap.dart';
import '../features/mood/application/mood_providers.dart';
import '../features/pairing/application/pending_invite.dart';
import '../features/settings/presentation/app_lock_gate.dart';
import '../core/widgets/adaptive.dart';
import 'router.dart';

class CoupleApp extends ConsumerStatefulWidget {
  const CoupleApp({super.key});

  @override
  ConsumerState<CoupleApp> createState() => _CoupleAppState();
}

class _CoupleAppState extends ConsumerState<CoupleApp> {
  StreamSubscription<Uri>? _linkSub;

  @override
  void initState() {
    super.initState();
    // Invite links look like https://<your-domain>/invite/ABC123
    _linkSub = AppLinks().uriLinkStream.listen((uri) {
      final segments = uri.pathSegments;
      if (segments.length >= 2 && segments.first == 'invite') {
        ref.read(pendingInviteCodeProvider.notifier).set(segments[1]);
      }
    });
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    // Watched here, not in the shell, so signing out or unpairing still clears them.
    ref.watch(momentReminderSyncProvider);
    // The partner's mood tints the whole app; MaterialApp animates the change (themeAnimationDuration).
    final mood = ref.watch(appMoodProvider);
    return MaterialApp.router(
      title: 'Twogether',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.forMood(mood, Brightness.light),
      darkTheme: AppTheme.forMood(mood, Brightness.dark),
      themeAnimationDuration: AppMotion.mood,
      themeAnimationCurve: Curves.easeInOut,
      routerConfig: router,
      builder: (context, child) {
        // One gradient behind every screen (screens are transparent); it follows the animated theme.
        final app = AnimatedGradientBackground(
          child: AppLockGate(child: child ?? const SizedBox.shrink()),
        );
        // Make a non-production build unmistakable.
        return KeyboardGapGuard(
          child: GentleTextScale(
            child: appEnv.isProd
                ? app
                : Banner(
                    message: 'DEV',
                    location: BannerLocation.topEnd,
                    child: app,
                  ),
          ),
        );
      },
    );
  }
}
