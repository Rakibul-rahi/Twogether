import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../profile/application/profile_providers.dart';
import '../application/album_providers.dart';

/// Camera or gallery (several at once) → upload each to [albumId]. Photos are downscaled on the
/// device first. Shows progress as "Adding 2 of 5…"; one failing photo doesn't stop the others.
Future<void> addPhotosToAlbum(BuildContext context, WidgetRef ref, String albumId) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_rounded),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(sheet, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_rounded),
            title: const Text('Choose from gallery'),
            subtitle: const Text('Pick as many as you like'),
            onTap: () => Navigator.pop(sheet, ImageSource.gallery),
          ),
        ]),
      ),
    ),
  );
  if (source == null) return;

  final picker = ImagePicker();
  final List<XFile> picked = source == ImageSource.camera
      ? [if (await picker.pickImage(source: source, maxWidth: 1600, imageQuality: 80) case final XFile f) f]
      : await picker.pickMultiImage(maxWidth: 1600, imageQuality: 80);
  if (picked.isEmpty || !context.mounted) return;

  final coupleId = ref.read(currentCoupleIdProvider);
  final uid = ref.read(currentUidProvider);
  if (coupleId == null || uid == null) return;
  final repo = ref.read(albumRepositoryProvider);
  final analytics = ref.read(analyticsProvider);
  final messenger = ScaffoldMessenger.of(context);

  var done = 0, failed = 0;
  Object? firstError;
  for (var i = 0; i < picked.length; i++) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      content: Text(picked.length == 1 ? 'Adding your photo…' : 'Adding ${i + 1} of ${picked.length}…'),
      duration: const Duration(minutes: 1),
    ));
    try {
      await repo.addPhoto(coupleId: coupleId, albumId: albumId, authorId: uid, file: File(picked[i].path));
      analytics.albumPhotoAdded();
      done++;
    } catch (e, st) {
      logHandledError(e, st, 'add album photo');
      firstError ??= e;
      failed++;
    }
  }
  messenger.hideCurrentSnackBar();
  if (failed == 0) {
    messenger.showSnackBar(SnackBar(content: Text(done == 1 ? 'Photo added.' : '$done photos added.')));
  } else {
    final why = friendlyError(firstError!, action: 'add your photo');
    messenger.showSnackBar(SnackBar(content: Text(done == 0 ? why : 'Added $done, $failed failed. $why')));
  }
}
