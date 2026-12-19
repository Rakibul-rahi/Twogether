import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/friendly_error.dart';
import '../application/couple_providers.dart';
import '../domain/couple.dart';

/// Asks when you see each other next and saves it for both of you (Home and the Together tab both use it).
Future<void> pickNextVisit(
  BuildContext context,
  WidgetRef ref,
  Couple couple,
) async {
  final now = DateTime.now();
  final picked = await showDatePicker(
    context: context,
    firstDate: now,
    lastDate: now.add(const Duration(days: 730)),
    initialDate: couple.nextVisitAt?.isAfter(now) == true
        ? couple.nextVisitAt!
        : now,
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
