import '../../../core/widgets/network_photo.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../calls/domain/call.dart';
import '../../calls/presentation/call_actions.dart';
import '../../../app/router.dart';
import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/mood_palette.dart';
import '../../../core/theme/mood_theme.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/access_gate.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/icon_tile.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/mood_avatar.dart';
import '../../../core/widgets/premium_card.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/screen_body.dart';
import '../../couple/application/couple_providers.dart';
import '../../couple/domain/couple.dart';
import '../../couple/presentation/next_visit_picker.dart';
import '../../home_widget/pin_action.dart';
import '../../letters/application/letters_providers.dart';
import '../domain/home_logic.dart';
import 'widgets/home_cards.dart';
import '../../wrapped/presentation/widgets/wrapped_entry_card.dart';
import '../../letters/domain/letter.dart';
import '../../letters/presentation/letters_screen.dart';
import '../../moments/application/moments_providers.dart';
import '../../moments/domain/moment.dart';
import '../../moments/presentation/add_moment.dart';
import '../../mood/application/mood_providers.dart';
import '../../mood/presentation/my_mood_card.dart';
import '../../profile/application/profile_providers.dart';
import '../../profile/domain/app_user.dart';
import '../../together/application/together_providers.dart';
import '../../../core/widgets/adaptive.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final couple = ref.watch(currentCoupleProvider).value;
    final partner = ref.watch(partnerProfileProvider).value;
    final me = ref.watch(currentUserProfileProvider).value;
    final access = ref.watch(accessProvider);
    final inviteLetter = ref.watch(inviteLetterProvider);
    final myMood = ref.watch(myMoodProvider);

    return Scaffold(
      appBar: AppBar(
        // Small "You & Sara" over a plain "Home", as in the design.
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (partner != null)
              Text(
                'You & ${partner.firstName}',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            Text(
              'Home',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
          if (access == Access.guest)
            TextButton(
              onPressed: () => context.push(Routes.signInExisting),
              child: const Text('Sign in'),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.md),
              child: Pressable(
                onTap: () => context.push(Routes.settings),
                semanticLabel: 'Profile & settings',
                child: MoodAvatar(
                  name: me?.displayName ?? '',
                  imageUrl: me?.photoUrl,
                  size: 34,
                  mood: myMood,
                ),
              ),
            ),
        ],
      ),
      body: ScreenBody(
        children: [
          if (access != Access.paired) ...[
            _WelcomeCard(
              access: access,
              name: (me?.displayName.trim().isNotEmpty ?? false)
                  ? me!.firstName
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            const _FeatureTour(),
            const SizedBox(height: AppSpacing.md),
          ],
          if (inviteLetter != null) ...[
            _InviteLetterCard(
              letter: inviteLetter,
              from: partner?.firstName ?? 'Your partner',
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          // How is my partner, what can I do now, what needs me: in that order.
          if (access == Access.paired) const HomeGreeting(),
          // One connection card: how they are, their time, and when you are together next.
          if (partner != null) ...[
            _PartnerHero(partner: partner, couple: couple),
            const SizedBox(height: AppSpacing.md),
          ] else if (couple != null) ...[
            _CountdownCard(couple: couple),
            const SizedBox(height: AppSpacing.md),
          ],
          _QuickActions(partnerName: partner?.firstName ?? 'your partner'),
          if (access == Access.paired) ...[
            const SizedBox(height: AppSpacing.md),
            const HomeQuestionCard(),
            const SizedBox(height: AppSpacing.md),
            const MyMoodCard(),
            const SizedBox(height: AppSpacing.lg),
            const WrappedEntryCard(onlyWhenNew: true),
            const HomeActivityList(),
            const _LatestMomentCard(),
          ],
        ],
      ),
    );
  }
}

/// Small uppercase label above a title. The only "chrome" text on a card.
class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall
          ?.copyWith(letterSpacing: 1.4),
    );
  }
}

/// The connection card: the partner with their mood ring, their time and mood, the next visit as a pill, and
/// three numbers (days together, days to the anniversary, the daily-question streak).
class _PartnerHero extends ConsumerWidget {
  const _PartnerHero({required this.partner, this.couple});

  final AppUser partner;
  final Couple? couple;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final mood = ref.watch(partnerMoodProvider);
    final m = MoodTheme.forMood(mood);
    final c = couple;

    final theirTime = partnerLocalTime(partner.utcOffsetMinutes, now);
    final start = partner.sleepStartMinutes, end = partner.sleepEndMinutes;
    final asleep =
        start != null &&
        end != null &&
        isWithinWindow(minutesSinceMidnight(theirTime), start, end);
    final muted = theme.colorScheme.onSurfaceVariant;
    final line = [
      '${DateFormat.jm().format(theirTime)} there',
      if (mood != null)
        'feeling ${mood.label.toLowerCase()}'
      else
        asleep ? 'probably asleep' : 'probably awake',
      if (partner.lastActiveAt != null)
        'active ${_ago(now.difference(partner.lastActiveAt!))}',
    ].join(' · ');

    final together = c?.relationshipStart == null
        ? null
        : now.difference(c!.relationshipStart!).inDays;
    final anniversary = nextAnniversary(c?.relationshipStart, now);
    final streak = ref.watch(questionStreakProvider).value;
    final big = isBigText(context);
    final avatar = MoodAvatar(
      name: partner.displayName,
      imageUrl: partner.photoUrl,
      size: 52,
      mood: mood,
      showGlow: true,
      breathing: mood != null,
    );
    // The name and the visit pill share a line while they fit; the pill goes under a long name.
    final who = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xxs,
            children: [
              Text(partner.firstName, style: theme.textTheme.headlineSmall),
              if (c != null) _VisitPill(couple: c, now: now),
            ],
          ),
        ),
        const SizedBox(height: 2),
        AnimatedSwitcher(
          duration: AppMotion.calm,
          switchInCurve: AppMotion.curve,
          child: Text(
            line,
            key: ValueKey(mood),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ),
      ],
    );
    final stats = [
      _Stat(
        value: together?.toString(),
        label: 'days together',
        onTap: () => context.push(Routes.settings),
      ),
      _Stat(
        value: anniversary?.daysAway.toString(),
        label: anniversary?.daysAway == 0
            ? 'anniversary today!'
            : 'to anniversary',
        onTap: () => context.push(Routes.settings),
      ),
      _Stat(value: streak?.toString(), label: 'day streak'),
    ];

    return PremiumCard(
      hero: true,
      tint: mood == null ? null : m.wash(theme.brightness),
      cornerWash: true,
      padding: const EdgeInsets.all(AppSpacing.md + 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Big text: the avatar above, so the name keeps the whole width.
          if (big) ...[
            avatar,
            const SizedBox(height: AppSpacing.sm),
            who,
          ] else
            Row(
              children: [
                avatar,
                const SizedBox(width: AppSpacing.md),
                Expanded(child: who),
              ],
            ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: _Hairline(),
          ),
          // Three across; under each other when the text is big.
          if (big)
            Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.sm,
              children: stats,
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (final st in stats) Expanded(child: st)],
            ),
        ],
      ),
    );
  }
}

/// The next visit, as a small pill: "12 days", "5 hours", or "Set visit". Tap to pick the date.
class _VisitPill extends ConsumerWidget {
  const _VisitPill({required this.couple, required this.now});

  final Couple couple;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final visit = couple.nextVisitAt;
    final left = visit == null || visit.isBefore(now)
        ? null
        : visit.difference(now);
    final text = left == null
        ? 'Set visit'
        : left.inDays >= 1
        ? '${left.inDays} ${left.inDays == 1 ? 'day' : 'days'}'
        : '${left.inHours} ${left.inHours == 1 ? 'hour' : 'hours'}';
    return Pressable(
      onTap: () => pickNextVisit(context, ref, couple),
      semanticLabel: left == null
          ? 'Set the date of your next visit'
          : 'Next time together in $text, ${DateFormat.yMMMMEEEEd().format(visit!)}',
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: accent.withValues(alpha: 0.35)),
        ),
        child: Text(
          text,
          style: theme.textTheme.labelMedium?.copyWith(
            color: accent,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// One number of the connection card: big serif figure, small label under it ("–" while unknown).
class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.onTap});

  final String? value;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value ?? '–', style: theme.textTheme.headlineSmall),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
    // Without a start date the first two are blank: tapping them leads to where it is set.
    final tap = onTap;
    if (value != null || tap == null) {
      return Semantics(
        label: '${value ?? 'No'} $label',
        excludeSemantics: true,
        child: body,
      );
    }
    return Pressable(
      onTap: tap,
      semanticLabel: '$label: set your together-since date in Settings',
      child: body,
    );
  }
}

/// The fine line between the parts of the connection card.
class _Hairline extends StatelessWidget {
  const _Hairline();

  @override
  Widget build(BuildContext context) =>
      Container(height: 1, color: MoodPalette.of(context).border);
}

String _ago(Duration d) => d.inMinutes < 2
    ? 'just now'
    : d.inHours < 1
    ? '${d.inMinutes}m ago'
    : d.inDays < 1
    ? '${d.inHours}h ago'
    : '${d.inDays}d ago';

class _CountdownCard extends ConsumerWidget {
  const _CountdownCard({required this.couple});

  final Couple couple;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PremiumCard(
    delay: const Duration(milliseconds: 80),
    onTap: () => pickNextVisit(context, ref, couple),
    semanticLabel: 'Next time together',
    child: _CountdownBody(couple: couple),
  );
}

/// "Next time together": the days to go, and how long you have been a couple.
class _CountdownBody extends ConsumerWidget {
  const _CountdownBody({required this.couple});

  final Couple couple;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final visit = couple.nextVisitAt;
    final together = couple.relationshipStart == null
        ? null
        : now.difference(couple.relationshipStart!).inDays;
    final upcoming = visit != null && !visit.isBefore(now);
    final anniversary = nextAnniversary(couple.relationshipStart, now);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Eyebrow('Next time together'),
        const SizedBox(height: AppSpacing.sm),
        if (!upcoming)
          Row(
            children: [
              const IconTile(Icons.calendar_today_rounded, size: 36),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Tap to set the date of your next visit',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          )
        else ...[
          _bigCountdown(theme, visit.difference(now), muted),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            DateFormat.yMMMMEEEEd().format(visit),
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
        ],
        if (together != null) ...[
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              _Pill(
                icon: Icons.favorite_rounded,
                text: '$together days together',
              ),
              if (anniversary != null)
                _Pill(
                  icon: Icons.cake_rounded,
                  text: anniversaryLine(anniversary),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _bigCountdown(ThemeData theme, Duration d, Color muted) {
    final days = d.inDays >= 1;
    final big = days ? '${d.inDays}' : '${d.inHours}';
    final unit = days
        ? (d.inDays == 1 ? ' day  ' : ' days  ')
        : (d.inHours == 1 ? ' hour  ' : ' hours  ');
    final rest = days ? '${d.inHours % 24}h' : '${d.inMinutes % 60}m';
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: big, style: theme.textTheme.displayMedium),
          TextSpan(
            text: unit,
            style: theme.textTheme.titleLarge?.copyWith(color: muted),
          ),
          TextSpan(
            text: rest,
            style: theme.textTheme.titleLarge?.copyWith(color: muted),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = MoodTheme.of(context).accentFor(theme.brightness);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: theme.colorScheme.primary),
            const SizedBox(width: 6),
            Flexible(child: Text(text, style: theme.textTheme.labelMedium)),
          ],
        ),
      ),
    );
  }
}

class _LatestMomentCard extends ConsumerWidget {
  const _LatestMomentCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moment = ref.watch(latestPartnerMomentProvider).value;
    if (moment == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final partnerName =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'them';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: PremiumCard(
        delay: const Duration(milliseconds: 160),
        padding: EdgeInsets.zero,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (moment.mediaUrl.isNotEmpty && moment.type == MomentType.photo)
                AspectRatio(
                  aspectRatio: 4 / 3,
                  child: NetworkPhoto(url: moment.mediaUrl, fitWidth: 1280),
                ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Eyebrow('Latest from $partnerName'),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      moment.caption ?? 'A new moment',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      '${formatMinutes(moment.localMinutes)} their time',
                      style: theme.textTheme.bodySmall,
                    ),
                    if (moment.type == MomentType.photo &&
                        moment.mediaUrl.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: TextButton.icon(
                          onPressed: () => pinToWidget(
                            context,
                            ref,
                            url: moment.mediaUrl,
                            caption: moment.caption,
                            from: partnerName,
                          ),
                          icon: const Icon(Icons.widgets_outlined, size: 18),
                          label: const Text('Show on my widget'),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActions extends ConsumerWidget {
  const _QuickActions({required this.partnerName});

  final String partnerName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> sendLove() async {
      if (!ensurePaired(context, ref)) return;
      final coupleId = ref.read(currentCoupleIdProvider);
      final uid = ref.read(currentUidProvider);
      if (coupleId == null || uid == null) return;
      HapticFeedback.mediumImpact();
      final sent = await guarded(
        context,
        () => ref.read(coupleRepositoryProvider).sendTap(coupleId, uid),
        action: 'send your tap',
      );
      if (sent) ref.read(analyticsProvider).tapSent();
      if (sent && context.mounted) {
        showSnack(context, '$partnerName will feel that.');
      }
    }

    final actions = [
      _RoundAction(
        icon: Icons.favorite_border_rounded,
        label: 'Send love',
        primary: true,
        onTap: sendLove,
      ),
      _RoundAction(
        icon: Icons.brush_outlined,
        label: 'Doodle',
        onTap: () {
          if (ensurePaired(context, ref)) context.push(Routes.doodle);
        },
      ),
      _RoundAction(
        icon: Icons.photo_camera_outlined,
        label: 'Moment',
        onTap: () {
          if (ensurePaired(context, ref)) addMoment(context, ref);
        },
      ),
      _RoundAction(
        icon: Icons.call_outlined,
        label: 'Call',
        onTap: () => startCallFromUi(context, ref, CallType.audio),
      ),
      _RoundAction(
        icon: Icons.videocam_outlined,
        label: 'Video',
        onTap: () => startCallFromUi(context, ref, CallType.video),
      ),
    ];
    // Five across; three per row when the text is big, so no label breaks inside a word.
    return LayoutBuilder(
      builder: (context, box) {
        final perRow = isBigText(context) && box.maxWidth < 600 ? 3 : 5;
        final width = box.maxWidth / perRow;
        return Wrap(
          runSpacing: AppSpacing.sm,
          children: [for (final a in actions) SizedBox(width: width, child: a)],
        );
      },
    );
  }
}

/// A round icon button with its label under it. The primary one (Send love) is tinted with the accent.
class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final line = MoodPalette.of(context).border;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: primary
                  ? accent.withValues(alpha: 0.14)
                  : theme.colorScheme.surfaceContainerHigh,
              border: Border.all(
                color: primary ? accent.withValues(alpha: 0.45) : line,
              ),
            ),
            child: Icon(
              icon,
              size: 22,
              color: primary ? accent : theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Top of Home before pairing: a hello plus the next step (sign up / sign in, or connect).
class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.access, this.name});

  final Access access;
  final String? name;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final signedIn = access == Access.signedIn;
    return PremiumCard(
      hero: true,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            Icons.favorite_rounded,
            size: 32,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            signedIn
                ? 'Welcome${name == null ? '' : ', $name'}.'
                : 'Feel closer, every day.',
            style: theme.textTheme.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            signedIn
                ? 'Connect with your partner to start sharing your days, questions and letters.'
                : 'A private space for the two of you, however far apart.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const AccessActions(),
        ],
      ),
    );
  }
}

/// What each tab offers, so visitors can see the app before signing up.
class _FeatureTour extends StatelessWidget {
  const _FeatureTour();

  static const _features = [
    (
      Icons.favorite_border_rounded,
      'Home',
      'See their mood and local time, and send love.',
    ),
    (
      Icons.photo_library_outlined,
      'Moments',
      'One shared feed of photo and video moments from both your days.',
    ),
    (
      Icons.chat_bubble_outline,
      'Chat',
      'Private messages and photos, and voice or video calls.',
    ),
    (
      Icons.auto_stories_outlined,
      'Memories',
      'Your timeline, photo albums, "Open When" letters and doodles.',
    ),
    (
      Icons.people_outline,
      'Together',
      'Games, the daily question, quizzes and date nights.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        children: [
          for (final (icon, title, text) in _features)
            ListTile(
              leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
              title: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              subtitle: Text(text),
            ),
        ],
      ),
    );
  }
}

/// The sealed message the partner left with their invite. It opens by itself right after joining
/// (InviteMessageScreen); if that didn't happen it is kept at the top of Home until it's opened.
class _InviteLetterCard extends ConsumerWidget {
  const _InviteLetterCard({required this.letter, required this.from});

  final Letter letter;
  final String from;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return PremiumCard(
      hero: true,
      tint: MoodTheme.of(context).wash(theme.brightness),
      cornerWash: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            Icons.mail_lock_rounded,
            size: 32,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '$from left you a sealed message',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'They wrote it when they made your invite code. It\'s been waiting for you.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          GradientButton(
            label: 'Open it',
            icon: Icons.drafts_rounded,
            onPressed: () => openIncomingLetter(context, ref, letter),
          ),
        ],
      ),
    );
  }
}
