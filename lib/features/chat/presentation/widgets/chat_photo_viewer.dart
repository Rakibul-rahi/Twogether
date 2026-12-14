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

/// Shows a picked picture full screen before it is sent.
/// Returns true only when the person taps Send; Cancel, the close button or Back return false.
Future<bool> confirmChatPhoto(BuildContext context, String localPath) async {
  final send = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => ChatPhotoPreview(localPath: localPath),
    ),
  );
  return send ?? false;
}

/// The picture about to be sent, with Cancel and Send.
class ChatPhotoPreview extends StatelessWidget {
  const ChatPhotoPreview({super.key, required this.localPath});

  final String localPath;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.topLeft,
              child: IconButton(
                tooltip: 'Cancel',
                color: Colors.white,
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ),
            Expanded(
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                child: Center(
                  child: Image.file(
                    File(localPath),
                    fit: BoxFit.contain,
                    semanticLabel: 'Photo to send',
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.broken_image_outlined,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Row(
                children: [
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).pop(true),
                    icon: const Icon(Icons.send_rounded),
                    label: const Text('Send'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
