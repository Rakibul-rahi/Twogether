import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../profile/application/profile_providers.dart';
import '../application/moments_providers.dart';
import '../domain/moment.dart';

/// Pick → caption → upload. Images are downscaled on-device and videos capped at 15s
/// to stay within Cloudinary's free plan.
Future<void> addMoment(BuildContext context, WidgetRef ref) async {
  final choice = await showModalBottomSheet<(ImageSource, MomentType)>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          leading: const Icon(Icons.photo_camera),
          title: const Text('Take a photo'),
          onTap: () => Navigator.pop(context, (ImageSource.camera, MomentType.photo)),
        ),
        ListTile(
          leading: const Icon(Icons.videocam),
          title: const Text('Record a short video'),
          onTap: () => Navigator.pop(context, (ImageSource.camera, MomentType.video)),
        ),
        ListTile(
          leading: const Icon(Icons.photo_library),
          title: const Text('Choose from gallery'),
          onTap: () => Navigator.pop(context, (ImageSource.gallery, MomentType.photo)),
        ),
      ]),
    ),
  );
  if (choice == null) return;

  final picker = ImagePicker();
  final (source, type) = choice;
  final XFile? picked = type == MomentType.photo
      ? await picker.pickImage(source: source, maxWidth: 1600, imageQuality: 80)
      : await picker.pickVideo(source: source, maxDuration: const Duration(seconds: 15));
  if (picked == null || !context.mounted) return;

  final caption = await _askCaption(context);
  if (caption == null || !context.mounted) return; // cancelled

  final coupleId = ref.read(currentCoupleIdProvider);
  final uid = ref.read(currentUidProvider);
  if (coupleId == null || uid == null) return;

  showSnack(context, 'Sharing your moment…');
  try {
    await ref.read(momentsRepositoryProvider).create(
          coupleId: coupleId,
          authorId: uid,
          file: File(picked.path),
          type: type,
          caption: caption,
        );
    ref.read(analyticsProvider).momentShared(type: type.name, hasCaption: caption.trim().isNotEmpty);
    if (context.mounted) showSnack(context, 'Moment shared 💛');
  } catch (e, st) {
    logHandledError(e, st);
    if (context.mounted) showSnack(context, friendlyError(e, action: 'share your moment'));
  }
}

Future<String?> _askCaption(BuildContext context) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Add a caption'),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: 200,
        decoration: const InputDecoration(hintText: 'What\'s happening?'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Share')),
      ],
    ),
  ).whenComplete(controller.dispose);
}
