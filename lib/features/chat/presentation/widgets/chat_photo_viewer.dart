import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/network_photo.dart';

/// Opens a chat picture full screen on black, pinch to zoom, tap or swipe down to close.
Future<void> openChatPhoto(
  BuildContext context, {
  String? url,
  String? localPath,
}) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (_, _, _) => ChatPhotoViewer(url: url, localPath: localPath),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

/// The full-screen picture itself.
class ChatPhotoViewer extends StatelessWidget {
  const ChatPhotoViewer({super.key, this.url, this.localPath});

  final String? url;
  final String? localPath;

  @override
  Widget build(BuildContext context) {
    final local = localPath;
    final remote = url;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Dismissible(
            key: const ValueKey('chat-photo-dismiss'),
            direction: DismissDirection.down,
            onDismissed: (_) => Navigator.of(context).pop(),
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                child: Center(
                  child: local != null
                      ? Image.file(File(local), fit: BoxFit.contain)
                      : remote != null
                      ? NetworkPhoto(
                          url: remote,
                          fitWidth: 1600,
                          fit: BoxFit.contain,
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: IconButton(
                tooltip: 'Close',
                color: Colors.white,
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
