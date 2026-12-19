import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/game_theme.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/widgets/access_gate.dart';
import '../../../../core/widgets/premium_card.dart';
import '../../../calls/domain/call.dart';
import '../../../couple/application/couple_providers.dart';
import '../../../couple/presentation/next_visit_picker.dart';
import '../../../calls/presentation/call_actions.dart';

/// A heading for a group of cards on the Together tab.
class TogetherHeading extends StatelessWidget {
  const TogetherHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
    child: Semantics(
      header: true,
      child: Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(letterSpacing: 1.4),
      ),
    ),
  );
}

class _SimpleCard extends StatelessWidget {
  const _SimpleCard({
    required this.icon,
    required this.title,
    required this.text,
    required this.onTap,
    this.delay,
  });

  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onTap;
  final Duration? delay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PremiumCard(
      delay: delay,
      onTap: onTap,
      semanticLabel: '$title. $text',
      child: Row(
        children: [
          Icon(icon, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                Text(
                  text,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

/// Draw a doodle for your partner. The drawing is kept in Memories, under Our Doodles.
class DoodleCard extends ConsumerWidget {
  const DoodleCard({super.key, required this.partner, this.delay});

  final String partner;
  final Duration? delay;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _SimpleCard(
    icon: Icons.brush_rounded,
    title: 'Send a doodle',
    text: 'Draw something for $partner. It is kept in Our Doodles.',
    delay: delay,
    onTap: () {
      if (ensurePaired(context, ref)) context.push(Routes.doodle);
    },
  );
}

/// Start a video call to play games on top of it.
class CallPlayCard extends ConsumerWidget {
  const CallPlayCard({super.key, this.delay});

  final Duration? delay;

  @override
  Widget build(BuildContext context, WidgetRef ref) => GameTheme(
    child: _SimpleCard(
      icon: Icons.videocam_rounded,
      title: 'Call & Play',
      text: 'Start a video call, then tap Play to play games on it.',
      delay: delay,
      onTap: () => startCallFromUi(context, ref, CallType.video),
    ),
  );
}

/// Set (or change) the date you see each other next. The countdown on Home shows it.
class NextVisitCard extends ConsumerWidget {
  const NextVisitCard({super.key, this.delay});

  final Duration? delay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final couple = ref.watch(currentCoupleProvider).value;
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final visit = couple?.nextVisitAt;
    final upcoming = visit != null && !visit.isBefore(now);
    return _SimpleCard(
      icon: Icons.flight_takeoff_rounded,
      title: 'Plan our next visit',
      text: upcoming
          ? '${DateFormat.yMMMMEEEEd().format(visit)}. Tap to change it.'
          : 'Pick the date you see each other next.',
      delay: delay,
      onTap: () {
        if (!ensurePaired(context, ref)) return;
        if (couple != null) pickNextVisit(context, ref, couple);
      },
    );
  }
}
