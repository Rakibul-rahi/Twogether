import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../couple/application/couple_providers.dart';
import '../../couple/domain/couple.dart';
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

    return Scaffold(
      appBar: AppBar(
        title: Text(partner == null ? 'Home' : 'You & ${partner.firstName}'),
        actions: [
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
          if (partner != null) _PartnerCard(partner: partner),
          const SizedBox(height: 12),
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
    await ref.read(coupleRepositoryProvider).setNextVisit(couple.id, picked);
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
              final coupleId = ref.read(currentCoupleIdProvider);
              final uid = ref.read(currentUidProvider);
              if (coupleId == null || uid == null) return;
              HapticFeedback.mediumImpact();
              await ref.read(coupleRepositoryProvider).sendTap(coupleId, uid);
              if (context.mounted) showSnack(context, '$partnerName will feel that 💓');
            },
            icon: const Icon(Icons.favorite),
            label: const Text('Thinking of you'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 20)),
            onPressed: () => addMoment(context, ref),
            icon: const Icon(Icons.add_a_photo),
            label: const Text('Moment'),
          ),
        ),
      ],
    );
  }
}
