import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/network_photo.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/text_prompt.dart';
import '../../profile/application/profile_providers.dart';
import '../application/album_providers.dart';
import '../domain/album.dart';
import '../../../core/widgets/screen_body.dart';

/// Asks for a name (new album or rename). Returns it trimmed, or null if cancelled.
Future<String?> askAlbumName(
  BuildContext context, {
  String? initial,
  required String title,
  required String confirm,
}) => promptText(
  context,
  title: title,
  confirm: confirm,
  initial: initial,
  hint: 'e.g. Our trip to Paris',
  maxLength: 60,
);

Future<void> createAlbumFlow(BuildContext context, WidgetRef ref) async {
  final name = await askAlbumName(
    context,
    title: 'New album',
    confirm: 'Create',
  );
  if (name == null || !context.mounted) return;
  final coupleId = ref.read(currentCoupleIdProvider);
  final uid = ref.read(currentUidProvider);
  if (coupleId == null || uid == null) return;
  String? id;
  final ok = await guarded(
    context,
    () async => id = await ref
        .read(albumRepositoryProvider)
        .createAlbum(coupleId, uid, name),
    action: 'create the album',
  );
  if (!ok) return;
  ref.read(analyticsProvider).albumCreated();
  if (context.mounted && id != null) context.push(Routes.album(id!));
}

class AlbumsScreen extends ConsumerWidget {
  const AlbumsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final albums = ref.watch(albumsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Photo Albums'),
        actions: [
          IconButton(
            tooltip: 'New album',
            onPressed: () => createAlbumFlow(context, ref),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: AsyncValueView<List<Album>>(
        value: albums,
        onRetry: () => ref.invalidate(albumsProvider),
        data: (list) {
          if (list.isEmpty) {
            return EmptyState(
              icon: Icons.photo_album_outlined,
              title: 'Your first album',
              text: 'A private place for the photos of your trips, dates and everyday days.',
              actionLabel: 'Create an album',
              onAction: () => createAlbumFlow(context, ref),
            );
          }
          return LayoutBuilder(
            builder: (context, box) {
              final (left, right) = screenSides(context, box.maxWidth);
              final columns = box.maxWidth >= 900
                  ? 4
                  : box.maxWidth >= 600
                  ? 3
                  : 2;
              return GridView.builder(
                padding: EdgeInsets.fromLTRB(
                  left,
                  AppSpacing.xs,
                  right,
                  AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
                ),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: AppSpacing.md,
                  crossAxisSpacing: AppSpacing.md,
                  childAspectRatio: 0.82,
                ),
                itemCount: list.length,
                itemBuilder: (context, i) => AlbumTile(
                  album: list[i],
                  onTap: () => context.push(Routes.album(list[i].id)),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// A rounded cover photo (the newest in the album) with the album's name over a soft shade.
class AlbumTile extends ConsumerWidget {
  const AlbumTile({super.key, required this.album, required this.onTap});

  final Album album;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cover = ref.watch(albumCoverProvider(album.id)).value;
    return Pressable(
      onTap: onTap,
      semanticLabel: 'Album ${album.name}',
      child: DecoratedBox(
        // A hairline over the cover's edge, not a shadow.
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(
            color: theme.brightness == Brightness.dark
                ? AppColors.darkLineStrong
                : AppColors.lightLine,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(
                color: theme.colorScheme.primary.withValues(alpha: 0.14),
              ),
              if (cover != null)
                NetworkPhoto(url: cover.mediaUrl, square: 500)
              else
                Center(
                  child: Icon(
                    Icons.photo_album_outlined,
                    size: 44,
                    color: theme.colorScheme.primary,
                  ),
                ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0x99000000)],
                    stops: [0.5, 1],
                  ),
                ),
              ),
              Positioned(
                left: AppSpacing.md,
                right: AppSpacing.md,
                bottom: AppSpacing.md,
                child: Text(
                  album.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
