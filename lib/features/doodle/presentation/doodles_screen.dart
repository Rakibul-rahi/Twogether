import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/access_gate.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/network_photo.dart';
import '../../../core/widgets/premium_card.dart';
import '../../../core/widgets/screen_body.dart';
import '../../couple/application/couple_providers.dart';
import '../application/doodle_providers.dart';
import '../domain/doodle.dart';

/// The Doodles tab: the doodle my partner last sent me, the one I last sent, and a way to draw a new one.
class DoodlesScreen extends ConsumerWidget {
  const DoodlesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'Your partner';
    return Scaffold(
      appBar: AppBar(title: const Text('Our Doodles')),
      body: ScreenBody(
        children: [
          GradientButton(
            label: 'Draw a doodle',
            icon: Icons.draw_rounded,
            onPressed: () {
              if (ensurePaired(context, ref)) context.push(Routes.doodle);
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          _DoodleSection(
            title: 'From $partner',
            provider: partnerDoodleProvider,
            emptyText: '$partner hasn\'t sent you a doodle yet.',
          ),
          const SizedBox(height: AppSpacing.lg),
          _DoodleSection(
            title: 'From you',
            provider: myDoodleProvider,
            emptyText:
                'Draw something for $partner. It shows on their home screen.',
          ),
        ],
      ),
    );
  }
}

class _DoodleSection extends ConsumerWidget {
  const _DoodleSection({
    required this.title,
    required this.provider,
    required this.emptyText,
  });

  final String title;
  final StreamProvider<Doodle?> provider;
  final String emptyText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.toUpperCase(),
          style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.4),
        ),
        const SizedBox(height: AppSpacing.xs),
        SizedBox(
          // AsyncValueView centres loading/error; give it room without needing a bounded parent.
          child: AsyncValueView<Doodle?>(
            value: ref.watch(provider),
            onRetry: () => ref.invalidate(provider),
            data: (d) => d == null ? _Empty(emptyText) : _DoodleCard(d),
          ),
        ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => PremiumCard(
    child: Row(
      children: [
        Icon(
          Icons.draw_outlined,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    ),
  );
}

class _DoodleCard extends StatelessWidget {
  const _DoodleCard(this.doodle);

  final Doodle doodle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final at = doodle.createdAt;
    final caption = doodle.caption;
    return PremiumCard(
      semanticLabel: 'Doodle',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: AspectRatio(
              aspectRatio: 1,
              child: NetworkPhoto(
                url: doodle.mediaUrl,
                fitWidth: 900,
                fit: BoxFit.contain,
              ),
            ),
          ),
          if (caption != null && caption.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(caption, style: theme.textTheme.titleMedium),
          ],
          if (at != null) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              DateFormat('d MMM, HH:mm').format(at.toLocal()),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
