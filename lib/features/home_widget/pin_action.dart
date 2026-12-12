import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'pinned_photo.dart';

/// "Show on my widget": makes [url] the picture on this phone's home-screen widget.
Future<void> pinToWidget(BuildContext context, WidgetRef ref, {required String url, String? caption, String from = ''}) async {
  final messenger = ScaffoldMessenger.of(context);
  await ref.read(pinnedPhotoProvider.notifier).pin(url: url, caption: caption, from: from);
  messenger.showSnackBar(const SnackBar(content: Text('Now on your home screen widget.')));
}
