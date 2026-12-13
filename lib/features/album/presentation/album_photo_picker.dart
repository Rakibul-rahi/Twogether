import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/network_photo.dart';
import '../../../core/widgets/pressable.dart';
import '../application/album_providers.dart';

/// Pick one photo from the shared albums (album list, then its photos). Returns its URL or null.
Future<String?> pickAlbumPhoto(BuildContext context) => showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _AlbumPhotoPicker(),
    );

class _AlbumPhotoPicker extends ConsumerStatefulWidget {
  const _AlbumPhotoPicker();

  @override
  ConsumerState<_AlbumPhotoPicker> createState() => _AlbumPhotoPickerState();
}

class _AlbumPhotoPickerState extends ConsumerState<_AlbumPhotoPicker> {
  String? _albumId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final height = MediaQuery.sizeOf(context).height * 0.7;
    final albums = ref.watch(albumsProvider);

    return SizedBox(
      height: height,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.xs),
            child: Row(children: [
              if (_albumId != null) IconButton(tooltip: 'Back to albums', onPressed: () => setState(() => _albumId = null), icon: const Icon(Icons.arrow_back_rounded)),
              Expanded(
                child: Text(_albumId == null ? 'Choose an album' : 'Choose a photo', style: theme.textTheme.headlineSmall),
              ),
            ]),
          ),
          Expanded(
            child: _albumId == null
                ? AsyncValueView(
                    value: albums,
                    data: (list) => list.isEmpty
                        ? const Center(child: Padding(padding: EdgeInsets.all(AppSpacing.lg), child: Text('No albums yet. Create one from Together → Albums first.', textAlign: TextAlign.center)))
                        : ListView(children: [
                            for (final a in list)
                              ListTile(
                                leading: const Icon(Icons.photo_album_outlined),
                                title: Text(a.name),
                                trailing: const Icon(Icons.chevron_right_rounded),
                                onTap: () => setState(() => _albumId = a.id),
                              ),
                          ]),
                  )
                : AsyncValueView(
                    value: ref.watch(albumPhotosProvider(_albumId!)),
                    data: (photos) => photos.isEmpty
                        ? const Center(child: Text('This album has no photos yet.'))
                        : GridView.builder(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 120, mainAxisSpacing: 6, crossAxisSpacing: 6),
                            itemCount: photos.length,
                            itemBuilder: (context, i) => Pressable(
                              onTap: () => Navigator.pop(context, photos[i].mediaUrl),
                              semanticLabel: photos[i].caption ?? 'Photo ${i + 1}',
                              child: ClipRRect(borderRadius: BorderRadius.circular(AppRadius.input), child: NetworkPhoto(url: photos[i].mediaUrl, square: 240)),
                            ),
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}
