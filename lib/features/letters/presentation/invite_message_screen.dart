import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/analytics/analytics.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/premium_card.dart';
import '../../../core/widgets/screen_body.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../application/letters_providers.dart';
import '../domain/letter.dart';
import '../../../core/widgets/adaptive.dart';

/// Marks the partner's invite message as opened and reads it. Safe to repeat after a failure.
final _inviteMessageProvider = FutureProvider.autoDispose
    .family<({String title, String body}), String>((ref, id) async {
      final repo = ref.watch(lettersRepositoryProvider);
      final analytics = ref.watch(analyticsProvider);
      final coupleId = ref.watch(currentCoupleIdProvider);
      // Just joined: our own profile may not show the couple yet. This runs again as soon as it does.
      if (coupleId == null) {
        return Completer<({String title, String body})>().future;
      }
      final letter = await repo.watchLetter(coupleId, id).first;
      // The rules only let the recipient read the body of an opened letter.
      if (letter != null && letter.status != LetterStatus.opened) {
        await repo.open(coupleId, id);
        analytics.letterOpened();
      }
      final content = await repo.readContent(coupleId, id);
      if (letter == null || content == null) {
        throw StateError('invite message missing');
      }
      return (title: letter.title, body: content.body);
    });

/// The first thing someone sees after joining with a code that carried a message: the message itself. Then Home.
/// If it can't load, or the app closes before it was opened, it stays offered at the top of Home.
class InviteMessageScreen extends ConsumerWidget {
  const InviteMessageScreen({super.key, required this.letterId});

  final String letterId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final from =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    final message = ref.watch(_inviteMessageProvider(letterId));
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (_, _) => context.go(Routes.home),
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: AsyncValueView(
                  value: message,
                  onRetry: () =>
                      ref.invalidate(_inviteMessageProvider(letterId)),
                  data: (m) => ScreenBody(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xl,
                    ),
                    children: [
                      Icon(
                        Icons.drafts_rounded,
                        size: 48,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'A message from $from',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        'Written for the moment you joined.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      PremiumCard(
                        child: Text(
                          m.body,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            height: 1.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              ContentWidth(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: isShortLandscape(context)
                        ? AppSpacing.xs
                        : AppSpacing.lg,
                  ),
                  child: GradientButton(
                    label: 'Continue to Home',
                    onPressed: () => context.go(Routes.home),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
