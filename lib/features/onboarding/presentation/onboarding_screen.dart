import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/notifications/push_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../profile/application/profile_providers.dart';
import '../application/onboarding_providers.dart';
import '../../../core/widgets/adaptive.dart';

/// "UTC+6", "UTC-3:30": how a time-zone offset is shown to people.
String formatUtcOffset(Duration offset) {
  final sign = offset.isNegative ? '-' : '+';
  final minutes = offset.inMinutes.abs();
  final h = minutes ~/ 60, m = minutes % 60;
  return 'UTC$sign$h${m == 0 ? '' : ':${m.toString().padLeft(2, '0')}'}';
}

/// The first-run flow after creating an account: three short intro pages, then your name, sleep window and
/// time zone, then the notification permission with a reason, then pairing.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.utcOffset});

  /// For tests; the app reads the phone's own time zone.
  final Duration? utcOffset;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const _intro = [
    (
      Icons.favorite_rounded,
      'Feel closer, every day',
      'See how they are feeling and what time it is for them, and send a little love whenever you think of them.',
    ),
    (
      Icons.auto_awesome_rounded,
      'Small things that matter',
      'Share moments, doodle on their home screen, answer a daily question, take quizzes and write Open When letters.',
    ),
    (
      Icons.lock_outline_rounded,
      'Just the two of you',
      'Everything stays between you and your partner. Nobody else can see it.',
    ),
  ];
  static const _aboutPage = 3, _notifyPage = 4;

  final _pages = PageController();
  final _name = TextEditingController();
  bool _nameTouched = false;
  int _page = 0;
  int? _sleepStart, _sleepEnd;
  bool _busy = false;
  final _pagesKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // The name given at sign-up, filled in as soon as the profile is there, unless they have started typing.
    ref.listenManual(currentUserProfileProvider, (_, next) {
      final saved = next.value?.displayName;
      if (!_nameTouched && saved != null && _name.text.isEmpty) {
        _name.text = saved;
      }
    }, fireImmediately: true);
    _name.addListener(() {
      if (_name.text.isNotEmpty) _nameTouched = true;
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    _name.dispose();
    super.dispose();
  }

  void _go(int page) {
    setState(() => _page = page);
    final reduce = MediaQuery.disableAnimationsOf(context);
    reduce
        ? _pages.jumpToPage(page)
        : _pages.animateToPage(
            page,
            duration: AppMotion.calm,
            curve: AppMotion.curve,
          );
  }

  Future<void> _pickSleep() async {
    final start = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 23, minute: 0),
      helpText: 'Usually asleep at',
    );
    if (start == null || !mounted) return;
    final end = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 7, minute: 0),
      helpText: 'Usually awake at',
    );
    if (end == null || !mounted) return;
    setState(() {
      _sleepStart = start.hour * 60 + start.minute;
      _sleepEnd = end.hour * 60 + end.minute;
    });
  }

  Future<void> _saveAbout() async {
    final uid = ref.read(currentUidProvider);
    final name = _name.text.trim();
    if (uid == null) return;
    setState(() => _busy = true);
    final ok = await guarded(
      context,
      () => ref
          .read(userRepositoryProvider)
          .updateProfile(
            uid,
            displayName: name.isEmpty ? null : name,
            sleepStart: _sleepStart,
            sleepEnd: _sleepEnd,
          ),
      action: 'save your details',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) _go(_notifyPage);
  }

  Future<void> _finish({required bool notifications}) async {
    setState(() => _busy = true);
    if (notifications) {
      try {
        await ref.read(messagingProvider).requestPermission();
      } catch (_) {
        // Declined or unavailable: not a reason to stop.
      }
    }
    await markPushPermissionAsked();
    await ref.read(onboardingProvider.notifier).complete();
    if (!mounted) return;
    final paired = ref.read(currentCoupleIdProvider) != null;
    context.go(paired ? Routes.home : Routes.pair);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final offset = widget.utcOffset ?? DateTime.now().timeZoneOffset;
    final onIntro = _page < _aboutPage;
    // On its side a phone is too low for a page with buttons under it: they go beside it.
    final side = isShortLandscape(context);
    final skip = TextButton(
      onPressed: () => _go(_aboutPage),
      child: const Text('Skip'),
    );
    final pages = KeyedSubtree(
      key: _pagesKey, // keeps the page when the phone is turned
      child: PageView(
        controller: _pages,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (final (icon, title, text) in _intro)
            _IntroPage(icon: icon, title: title, text: text),
          _AboutPage(
            name: _name,
            sleepStart: _sleepStart,
            sleepEnd: _sleepEnd,
            offset: formatUtcOffset(offset),
            onPickSleep: _pickSleep,
          ),
          const _NotifyPage(),
        ],
      ),
    );
    final bottom = Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        side ? AppSpacing.xs : AppSpacing.lg,
      ),
      child: Column(
        children: [
          if (_page < _aboutPage)
            GradientButton(label: 'Next', onPressed: () => _go(_page + 1)),
          if (_page == _aboutPage)
            GradientButton(
              label: 'Continue',
              loading: _busy,
              onPressed: _saveAbout,
            ),
          if (_page == _notifyPage) ...[
            GradientButton(
              label: 'Turn on notifications',
              icon: Icons.notifications_active_outlined,
              loading: _busy,
              onPressed: () => _finish(notifications: true),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextButton(
              onPressed: _busy ? null : () => _finish(notifications: false),
              child: Text('Not now', style: theme.textTheme.labelLarge),
            ),
          ],
        ],
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: side ? 900 : AppSpacing.maxContentWidth,
            ),
            child: side
                ? Row(
                    children: [
                      Expanded(child: pages),
                      SizedBox(
                        width: 280,
                        child: Center(
                          child: SingleChildScrollView(
                            child: Column(
                              children: [
                                if (onIntro) skip,
                                _Dots(count: 5, index: _page),
                                bottom,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      SizedBox(
                        height: 56,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: onIntro
                              ? Padding(
                                  padding: const EdgeInsets.only(
                                    right: AppSpacing.xs,
                                  ),
                                  child: skip,
                                )
                              : null,
                        ),
                      ),
                      Expanded(child: pages),
                      const SizedBox(height: AppSpacing.sm),
                      _Dots(count: 5, index: _page),
                      bottom,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _IntroPage extends StatelessWidget {
  const _IntroPage({
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CenteredBody(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primaryContainer,
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Icon(icon, size: 56, color: theme.colorScheme.primary),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Semantics(
            header: true,
            child: Text(
              title,
              style: theme.textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            text,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _AboutPage extends StatelessWidget {
  const _AboutPage({
    required this.name,
    required this.sleepStart,
    required this.sleepEnd,
    required this.offset,
    required this.onPickSleep,
  });

  final TextEditingController name;
  final int? sleepStart;
  final int? sleepEnd;
  final String offset;
  final VoidCallback onPickSleep;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              'A little about you',
              style: theme.textTheme.headlineMedium,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'So your partner sees the right name and knows when you are asleep.',
            style: muted,
          ),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: name,
            textCapitalization: TextCapitalization.words,
            maxLength: 40,
            decoration: const InputDecoration(labelText: 'Your name'),
          ),
          const SizedBox(height: AppSpacing.sm),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.bedtime_outlined),
            title: const Text('Sleep schedule'),
            subtitle: Text(
              sleepStart == null
                  ? 'Optional. Tap to set.'
                  : '${formatMinutes(sleepStart!)} – ${formatMinutes(sleepEnd ?? 420)}',
            ),
            onTap: onPickSleep,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.public_rounded),
            title: Text('Time zone: $offset'),
            subtitle: const Text(
              'Taken from your phone, so they see your local time.',
            ),
          ),
        ],
      ),
    );
  }
}

class _NotifyPage extends StatelessWidget {
  const _NotifyPage();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CenteredBody(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primaryContainer,
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Icon(
                Icons.notifications_none_rounded,
                size: 56,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Semantics(
            header: true,
            child: Text(
              'Know when they think of you',
              style: theme.textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'We\'ll only nudge you when your partner sends love, a doodle, a moment, a letter or a quiz. Nothing else, and you can change it any time in your phone settings.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: 'Step ${index + 1} of $count',
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: AppMotion.press,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: i == index ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                color: i == index
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outlineVariant,
              ),
            ),
        ],
      ),
    );
  }
}
