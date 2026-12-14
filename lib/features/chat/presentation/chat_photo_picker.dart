import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/errors/friendly_error.dart';

/// A picture chosen for chat: already downscaled, with its pixel size.
typedef PickedChatPhoto = ({String path, int width, int height});

/// Opens the camera or gallery. A seam so tests can choose a picture without a phone.
typedef ChatPhotoPicker = Future<PickedChatPhoto?> Function(ImageSource source);

/// The biggest picture sent (after downscaling): the same limit as moments.
const chatMaxPhotoBytes = 10 * 1024 * 1024;

final chatPhotoPickerProvider = Provider<ChatPhotoPicker>(
  (ref) => pickChatPhoto,
);

/// Picks a photo, scaled to at most 1600 px wide at 80% quality like moments, and reads its size.
/// Returns null if the person cancelled.
Future<PickedChatPhoto?> pickChatPhoto(ImageSource source) async {
  final picked = await ImagePicker().pickImage(
    source: source,
    maxWidth: 1600,
    imageQuality: 80,
  );
  if (picked == null) return null;
  if (await File(picked.path).length() > chatMaxPhotoBytes) {
    throw FriendlyException(
      'That photo is too large to send. Try a smaller one.',
    );
  }
  final codec = await ui.instantiateImageCodec(await picked.readAsBytes());
  try {
    final frame = await codec.getNextFrame();
    final size = (
      path: picked.path,
      width: frame.image.width,
      height: frame.image.height,
    );
    frame.image.dispose();
    return size;
  } finally {
    codec.dispose();
  }
}
