import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/network_photo.dart';
import '../../../core/widgets/text_prompt.dart';
import '../../couple/application/couple_providers.dart';
import '../../home_widget/pin_action.dart';
import '../../profile/application/profile_providers.dart';
import '../application/album_providers.dart';
import '../domain/album.dart';

/// Full-screen, swipeable, pinch-to-zoom photo viewer on a black backdrop.
Future<void> openPhotoViewer(BuildContext context, {required String albumId, required List<AlbumPhoto> photos, required int initialIndex}) {
  return Navigator.of(context).push(PageRouteBuilder<void>(
    opaque: false,
    barrierColor: Colors.black,
    transitionDuration: AppMotion.calm,
    pageBuilder: (_, _, _) => PhotoViewer(albumId: albumId, initialPhotos: photos, initialIndex: initialIndex),
    transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
  ));
}

class PhotoViewer extends ConsumerStatefulWidget {
  const PhotoViewer({super.key, required this.albumId, required this.initialPhotos, required this.initialIndex});

  final String albumId;
  final List<AlbumPhoto> initialPhotos;
  final int initialIndex;

  @override
  ConsumerState<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends ConsumerState<PhotoViewer> {
  late final PageController _page = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;
  bool _chrome = true;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Follows the live list so a delete or caption edit shows at once.
    final photos = ref.watch(albumPhotosProvider(widget.albumId)).value ?? widget.initialPhotos;
    if (photos.isEmpty) return const Scaffold(backgroundColor: Colors.black);
    final index = _index.clamp(0, photos.length - 1);
    final photo = photos[index];
    final uid = ref.watch(currentUidProvider);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _page,
            itemCount: photos.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) => GestureDetector(
              onTap: () => setState(() => _chrome = !_chrome),
              child: InteractiveViewer(
                maxScale: 5,
                child: Center(child: Hero(tag: 'photo-${photos[i].id}', child: NetworkPhoto(url: photos[i].mediaUrl, fitWidth: 1600, fit: BoxFit.contain))),
              ),
            ),
          ),
          AnimatedOpacity(
            opacity: _chrome ? 1 : 0,
            duration: AppMotion.calm,
            child: IgnorePointer(
              ignoring: !_chrome,
              child: Column(
                children: [
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                      child: Row(children: [
                        IconButton(tooltip: 'Close', color: Colors.white, onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded)),
                        const Spacer(),
                        Text('${index + 1} / ${photos.length}', style: theme.textTheme.labelMedium?.copyWith(color: Colors.white70)),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Show on my widget',
                          color: Colors.white,
                          onPressed: () => pinToWidget(context, ref, url: photo.mediaUrl, caption: photo.caption, from: photo.authorId == uid ? '' : (ref.read(partnerProfileProvider).value?.firstName ?? '')),
                          icon: const Icon(Icons.widgets_outlined),
                        ),
                        if (photo.authorId == uid)
                          IconButton(tooltip: 'Edit caption', color: Colors.white, onPressed: () => _editCaption(photo), icon: const Icon(Icons.edit_rounded)),
                        IconButton(tooltip: 'Delete photo', color: Colors.white, onPressed: () => _delete(photo), icon: const Icon(Icons.delete_outline_rounded)),
                      ]),
                    ),
                  ),
                  const Spacer(),
                  if ((photo.caption ?? '').isNotEmpty || photo.createdAt != null)
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xl, AppSpacing.lg, AppSpacing.lg + MediaQuery.paddingOf(context).bottom),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xCC000000)]),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if ((photo.caption ?? '').isNotEmpty) Text(photo.caption!, style: theme.textTheme.titleLarge?.copyWith(color: Colors.white)),
                          if (photo.createdAt != null)
                            Text(DateFormat.yMMMMd().format(photo.createdAt!), style: theme.textTheme.bodySmall?.copyWith(color: Colors.white70)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editCaption(AlbumPhoto photo) async {
    final text = await promptText(context, title: 'Caption', confirm: 'Save', initial: photo.caption, hint: 'Say something about this photo', maxLength: 200, allowEmpty: true);
    final coupleId = ref.read(currentCoupleIdProvider);
    if (text == null || coupleId == null || !mounted) return;
    await guarded(context, () => ref.read(albumRepositoryProvider).setCaption(coupleId, widget.albumId, photo.id, text), action: 'save the caption');
  }

  Future<void> _delete(AlbumPhoto photo) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: const Text('Delete this photo?'),
        content: const Text('It is removed for both of you. This can\'t be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete')),
        ],
      ),
    );
    final coupleId = ref.read(currentCoupleIdProvider);
    if (sure != true || coupleId == null || !mounted) return;
    final only = (ref.read(albumPhotosProvider(widget.albumId)).value ?? widget.initialPhotos).length == 1;
    final ok = await guarded(context, () => ref.read(albumRepositoryProvider).deletePhoto(coupleId, widget.albumId, photo.id), action: 'delete the photo');
    if (ok && only && mounted) Navigator.of(context).pop();
  }
}
