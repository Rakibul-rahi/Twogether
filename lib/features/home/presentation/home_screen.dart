import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/access_gate.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../couple/application/couple_providers.dart';
import '../../couple/domain/couple.dart';
import '../../letters/application/letters_providers.dart';
import '../../letters/domain/letter.dart';
import '../../letters/presentation/letters_screen.dart';
import '../../mood/presentation/mood_card.dart';
import '../../moments/application/moments_providers.dart';
import '../../moments/domain/moment.dart';
import '../../moments/presentation/add_moment.dart';
import '../../profile/application/profile_providers.dart';
import '../../profile/domain/app_user.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final couple = ref.watch(currentCoupleProvider).value;
    final partner = ref.watch(partnerProfileProvider).value;
    final me = ref.watch(currentUserProfileProvider).value;
    final access = ref.watch(accessProvider);
    final inviteLetter = ref.watch(inviteLetterProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(partner == null ? 'Home' : 'You & ${partner.firstName}'),
        actions: [
          if (access == Access.guest)
            TextButton(onPressed: () => context.push(Routes.signInExisting), child: const Text('Sign in'))
          else
            IconButton(
              tooltip: 'Profile & settings',
              onPressed: () => context.push(Routes.settings),
              icon: CircleAvatar(child: Text((me?.displayName.isNotEmpty ?? false) ? me!.displayName[0] : '?')),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (access != Access.paired) ...[
            _WelcomeCard(access: access, name: (me?.displayName.trim().isNotEmpty ?? false) ? me!.firstName : null),
            const SizedBox(height: 12),
            const _FeatureTour(),
            const SizedBox(height: 12),
          ],
          if (inviteLetter != null) ...[
            _InviteLetterCard(letter: inviteLetter, from: partner?.firstName ?? 'Your partner'),
            const SizedBox(height: 12),
          ],
          if (partner != null) _PartnerCard(partner: partner),
          const SizedBox(height: 12),
          if (access == Access.paired) ...[
            const MoodCard(),
            const SizedBox(height: 12),
          ],
          if (couple != null) _CountdownCard(couple: couple),
          const SizedBox(height: 12),
          const _LatestMomentCard(),
          const SizedBox(height: 12),
          _QuickActions(partnerName: partner?.firstName ?? 'your partner'),
        ],
      ),
    );
  }
}

class _PartnerCard extends ConsumerWidget {
  const _PartnerCard({required this.partner});

  final AppUser partner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final theirTime = partnerLocalTime(partner.utcOffsetMinutes, now);
    final start = partner.sleepStartMinutes, end = partner.sleepEndMinutes;
    final asleep = start != null && end != null && isWithinWindow(minutesSinceMidnight(theirTime), start, end);
    final theme = Theme.of(context);

    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Icon(asleep ? Icons.bedtime : Icons.wb_sunny, size: 40),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('It\'s ${DateFormat.jm().format(theirTime)} for ${partner.firstName}',
                      style: theme.textTheme.titleMedium),
                  Text(asleep ? 'Probably sleeping 😴' : 'Probably awake'),
                  if (partner.lastActiveAt != null)
                    Text('Active ${_ago(now.difference(partner.lastActiveAt!))}', style: theme.textTheme.bodySmall),
                  // TODO: weather in their city (needs a weather API + their location).
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _ago(Duration d) => d.inMinutes < 2
      ? 'just now'
      : d.inHours < 1
          ? '${d.inMinutes}m ago'
          : d.inDays < 1
              ? '${d.inHours}h ago'
              : '${d.inDays}d ago';
}

class _CountdownCard extends ConsumerWidget {
  const _CountdownCard({required this.couple});

  final Couple couple;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final theme = Theme.of(context);
    final visit = couple.nextVisitAt;
    final together = couple.relationshipStart == null ? null : now.difference(couple.relationshipStart!).inDays;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _pickVisitDate(context, ref),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Next time together', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              if (visit == null || visit.isBefore(now))
                const Text('Tap to set the date of your next visit')
              else ...[
                Text(_countdown(visit.difference(now)), style: theme.textTheme.displaySmall),
                Text(DateFormat.yMMMMEEEEd().format(visit)),
              ],
              if (together != null) ...[
                const SizedBox(height: 8),
                Text('$together days together 💛', style: theme.textTheme.bodySmall),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _countdown(Duration d) =>
      d.inDays >= 1 ? '${d.inDays} days, ${d.inHours % 24}h' : '${d.inHours}h ${d.inMinutes % 60}m';

  Future<void> _pickVisitDate(BuildContext context, WidgetRef ref) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: now.add(const Duration(days: 730)),
      initialDate: couple.nextVisitAt?.isAfter(now) == true ? couple.nextVisitAt! : now,
      helpText: 'When do you see each other next?',
    );
    if (picked == null) return;
    if (!context.mounted) return;
    await guarded(
      context,
      () => ref.read(coupleRepositoryProvider).setNextVisit(couple.id, picked),
      action: 'save the date',
    );
  }
}

class _LatestMomentCard extends ConsumerWidget {
  const _LatestMomentCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moment = ref.watch(latestPartnerMomentProvider).value;
    if (moment == null) return const SizedBox.shrink();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (moment.mediaUrl.isNotEmpty && moment.type == MomentType.photo)
            AspectRatio(aspectRatio: 4 / 3, child: CachedNetworkImage(imageUrl: moment.mediaUrl, fit: BoxFit.cover)),
          ListTile(
            title: Text(moment.caption ?? 'A new moment'),
            subtitle: Text('Their latest moment · ${formatMinutes(moment.localMinutes)} their time'),
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends ConsumerWidget {
  const _QuickActions({required this.partnerName});

  final String partnerName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 20)),
            onPressed: () async {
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
              if (sent && context.mounted) showSnack(context, '$partnerName will feel that 💓');
            },
            icon: const Icon(Icons.favorite),
            label: const Text('Thinking of you'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 20)),
            onPressed: () {
              if (ensurePaired(context, ref)) addMoment(context, ref);
            },
            icon: const Icon(Icons.add_a_photo),
            label: const Text('Moment'),
          ),
        ),
      ],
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
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(Icons.favorite, size: 40, color: theme.colorScheme.primary),
            const SizedBox(height: 8),
            Text(
              signedIn ? 'Welcome${name == null ? '' : ', $name'}!' : 'Feel closer, every day.',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(signedIn
                ? 'Connect with your partner to start sharing your days, questions and letters.'
                : 'A private space for the two of you, however far apart. Here is what you can do together.'),
            const SizedBox(height: 16),
            const AccessActions(),
          ],
        ),
      ),
    );
  }
}

/// What each tab offers, so visitors can see the app before signing up.
class _FeatureTour extends StatelessWidget {
  const _FeatureTour();

  static const _features = [
    (Icons.favorite_border, 'Home', 'See their local time, count down to your next visit, and send a "thinking of you" buzz.'),
    (Icons.view_agenda_outlined, 'Our Day', 'Share photo and video moments side by side, lined up by each of your local times.'),
    (Icons.forum_outlined, 'Together', 'Answer a daily question. Answers stay hidden until you have both replied.'),
    (Icons.mail_outline, 'Letters', 'Write "Open when..." letters that unlock on a date or whenever they are needed.'),
  ];

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          for (final (icon, title, text) in _features)
            ListTile(leading: Icon(icon), title: Text(title), subtitle: Text(text)),
        ],
      ),
    );
  }
}

/// The sealed message the partner left with their invite. Offered right after joining,
/// and kept at the top of Home until it's opened.
class _InviteLetterCard extends ConsumerStatefulWidget {
  const _InviteLetterCard({required this.letter, required this.from});

  final Letter letter;
  final String from;

  @override
  ConsumerState<_InviteLetterCard> createState() => _InviteLetterCardState();
}

class _InviteLetterCardState extends ConsumerState<_InviteLetterCard> {
  @override
  void initState() {
    super.initState();
    if (ref.read(justJoinedLetterProvider) == widget.letter.id) {
      ref.read(justJoinedLetterProvider.notifier).set(null);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) openIncomingLetter(context, ref, widget.letter);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.mail_lock, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('${widget.from} left you a sealed message', style: theme.textTheme.titleMedium),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text('They wrote it when they made your invite code. It\'s been waiting for you.'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => openIncomingLetter(context, ref, widget.letter),
              icon: const Icon(Icons.drafts),
              label: const Text('Open it'),
            ),
          ],
        ),
      ),
    );
  }
}
