import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config/app_env.dart';
import '../features/mood/application/mood_providers.dart';
import '../features/pairing/application/pending_invite.dart';
import '../features/settings/presentation/app_lock_gate.dart';
import 'router.dart';
import 'theme.dart';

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
    // The partners' mood tints the whole app (animated by MaterialApp's theme transition).
    final seed = ref.watch(appMoodProvider)?.color ?? AppTheme.defaultSeed;
    return MaterialApp.router(
      title: 'Couple',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(seed),
      darkTheme: AppTheme.dark(seed),
      routerConfig: router,
      builder: (context, child) {
        final app = AppLockGate(child: child ?? const SizedBox.shrink());
        // Make a non-production build unmistakable.
        return appEnv.isProd ? app : Banner(message: 'DEV', location: BannerLocation.topEnd, child: app);
      },
    );
  }
}
