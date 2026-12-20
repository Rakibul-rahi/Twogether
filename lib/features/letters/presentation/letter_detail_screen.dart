import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/async_value_view.dart';
import '../../profile/application/profile_providers.dart';
import '../application/letters_providers.dart';
import '../domain/letter.dart';
import '../../../core/widgets/screen_body.dart';

final _letterContentProvider = FutureProvider.family<LetterContent?, String>((ref, id) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  if (coupleId == null) return null;
  return ref.watch(lettersRepositoryProvider).readContent(coupleId, id);
});

class LetterDetailScreen extends ConsumerWidget {
  const LetterDetailScreen({super.key, required this.letterId});

  final String letterId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final letter = ref.watch(lettersProvider).value?.where((l) => l.id == letterId).firstOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(letter?.title ?? 'Letter')),
      body: AsyncValueView(
        value: ref.watch(_letterContentProvider(letterId)),
        onRetry: () => ref.invalidate(_letterContentProvider(letterId)),
        data: (content) => ScreenBody(
          padding: const EdgeInsets.symmetric(vertical: 24),
          children: [
            Text(
              content?.body ?? 'This letter is still sealed.',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}
