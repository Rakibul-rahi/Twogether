import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/network_photo.dart';
import '../../../core/widgets/pressable.dart';
import '../../profile/application/profile_providers.dart';
import '../application/album_providers.dart';
import '../domain/album.dart';
import '../../../core/widgets/screen_body.dart';
import 'add_photos.dart';
import 'albums_screen.dart';
import 'photo_viewer.dart';

class AlbumDetailScreen extends ConsumerWidget {
  const AlbumDetailScreen({super.key, required this.albumId});

  final String albumId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final album = ref.watch(albumsProvider).value?.where((a) => a.id == albumId).firstOrNull;
    final photos = ref.watch(albumPhotosProvider(albumId));

    return Scaffold(
      appBar: AppBar(
        title: Text(album?.name ?? 'Album'),
        actions: [
          if (album != null)
            PopupMenuButton<String>(
              tooltip: 'Album options',
              onSelected: (v) => v == 'rename' ? _rename(context, ref, album) : _delete(context, ref, album),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'rename', child: Text('Rename')),
                PopupMenuItem(value: 'delete', child: Text('Delete album')),
              ],
            ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: photos.hasValue
          ? GradientButton(label: 'Add photos', icon: Icons.add_a_photo_rounded, expanded: false, onPressed: () => addPhotosToAlbum(context, ref, albumId))
          : null,
      body: AsyncValueView<List<AlbumPhoto>>(
        value: photos,
        onRetry: () => ref.invalidate(albumPhotosProvider(albumId)),
        data: (list) {
          if (list.isEmpty) {
            return const EmptyState(
              icon: Icons.add_photo_alternate_outlined,
              title: 'Nothing here yet',
              text: 'Add the first photo. Both of you can add to this album.',
              bottomSpace: 72,
            );
          }
          return LayoutBuilder(builder: (context, box) {
            final (left, right) = screenSides(context, box.maxWidth);
            final columns = box.maxWidth >= 900 ? 6 : box.maxWidth >= 600 ? 4 : 3;
            return GridView.builder(
              padding: EdgeInsets.fromLTRB(left, AppSpacing.xs, right, 120 + MediaQuery.paddingOf(context).bottom),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: columns, mainAxisSpacing: 6, crossAxisSpacing: 6),
              itemCount: list.length,
              itemBuilder: (context, i) => Pressable(
                onTap: () => openPhotoViewer(context, albumId: albumId, photos: list, initialIndex: i),
                semanticLabel: list[i].caption ?? 'Photo ${i + 1}',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.input),
                  child: Hero(tag: 'photo-${list[i].id}', child: NetworkPhoto(url: list[i].mediaUrl, square: 360)),
                ),
              ),
            );
          });
        },
      ),
    );
  }

  Future<void> _rename(BuildContext context, WidgetRef ref, Album album) async {
    final name = await askAlbumName(context, initial: album.name, title: 'Rename album', confirm: 'Save');
    final coupleId = ref.read(currentCoupleIdProvider);
    if (name == null || name == album.name || coupleId == null || !context.mounted) return;
    await guarded(context, () => ref.read(albumRepositoryProvider).renameAlbum(coupleId, album.id, name), action: 'rename the album');
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Album album) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: Text('Delete "${album.name}"?'),
        content: const Text('All its photos are removed for both of you. This can\'t be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete')),
        ],
      ),
    );
    final coupleId = ref.read(currentCoupleIdProvider);
    if (sure != true || coupleId == null || !context.mounted) return;
    final ok = await guarded(context, () => ref.read(albumRepositoryProvider).deleteAlbum(coupleId, album.id), action: 'delete the album');
    if (ok && context.mounted) context.pop();
  }
}
