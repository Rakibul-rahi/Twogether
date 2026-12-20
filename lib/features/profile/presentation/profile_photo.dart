import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/adaptive.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/soft_avatar.dart';
import '../application/profile_providers.dart';

/// Opens the camera or gallery and returns the photo's path, or null if the person cancelled.
/// A seam so tests can choose a picture without a phone.
final profilePhotoPickerProvider =
    Provider<Future<String?> Function(ImageSource source)>(
      (ref) =>
          (source) async => (await ImagePicker().pickImage(
            source: source,
            preferredCameraDevice: CameraDevice.front,
            maxWidth: 1024,
            maxHeight: 1024,
            imageQuality: 85,
          ))?.path,
    );

enum _Choice { camera, gallery, remove }

/// The user's own photo at the top of the profile screen: tap to add, change or remove it.
class ProfilePhotoEditor extends ConsumerStatefulWidget {
  const ProfilePhotoEditor({super.key});

  @override
  ConsumerState<ProfilePhotoEditor> createState() => _ProfilePhotoEditorState();
}

class _ProfilePhotoEditorState extends ConsumerState<ProfilePhotoEditor> {
  bool _busy = false;

  Future<void> _change() async {
    final uid = ref.read(currentUidProvider);
    if (uid == null || _busy) return;
    final current = ref.read(currentUserProfileProvider).value?.photoUrl;
    final choice = await showModalBottomSheet<_Choice>(
      context: context,
      builder: (sheet) => SheetList(
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_rounded),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(sheet, _Choice.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_rounded),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(sheet, _Choice.gallery),
          ),
          if (current != null)
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded),
              title: const Text('Remove photo'),
              onTap: () => Navigator.pop(sheet, _Choice.remove),
            ),
        ],
      ),
    );
    if (choice == null || !mounted) return;

    // Read before the awaits: the person may leave this screen while the photo uploads.
    final users = ref.read(userRepositoryProvider);
    final analytics = ref.read(analyticsProvider);
    final pick = ref.read(profilePhotoPickerProvider);
    setState(() => _busy = true);
    if (choice == _Choice.remove) {
      await guarded(
        context,
        () => users.removePhoto(uid, current),
        action: 'remove your photo',
      );
    } else {
      await guarded(context, () async {
        final path = await pick(
          choice == _Choice.camera ? ImageSource.camera : ImageSource.gallery,
        );
        if (path == null) return;
        await users.setPhoto(uid, File(path), replacing: current);
        analytics.profilePhotoSet();
      }, action: 'save your photo');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProfileProvider).value;
    final theme = Theme.of(context);
    final label = _busy
        ? 'Saving…'
        : me?.photoUrl == null
        ? 'Add a photo'
        : 'Change photo';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Center(
        child: Pressable(
          onTap: _busy ? null : _change,
          semanticLabel: label,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  SoftAvatar(
                    name: me?.displayName ?? '',
                    imageUrl: me?.photoUrl,
                    size: 104,
                    showGlow: false,
                  ),
                  if (_busy)
                    const CircularProgressIndicator()
                  else
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: theme.colorScheme.primary,
                        child: Icon(
                          Icons.photo_camera_rounded,
                          size: 18,
                          color: theme.colorScheme.onPrimary,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                label,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
