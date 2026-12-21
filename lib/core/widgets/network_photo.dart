import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../backend/media_urls.dart';
import '../theme/app_theme.dart';

/// A private photo that fades in over a soft tinted placeholder. [url] is the locator a document stores; the
/// viewable, signed URL for the size asked comes from the Worker (see [MediaUrlSigner]). Grids ask for a small
/// square ([square]), full-screen views for a width ([fitWidth]).
class NetworkPhoto extends ConsumerWidget {
  const NetworkPhoto({
    super.key,
    required this.url,
    this.square,
    this.fit = BoxFit.cover,
    this.fitWidth,
    this.face = false,
    this.placeholder,
  });

  final String url;

  /// Pixel size of a cropped square thumbnail (e.g. 400), or null for the full image.
  final int? square;

  /// For full-screen viewing: limits the width, keeps proportions. Without it (and [square]) the largest size.
  final int? fitWidth;
  final BoxFit fit;

  /// Centres the [square] crop on a face, for profile photos.
  final bool face;

  /// Shown while loading and if the photo can't be loaded, instead of the plain tint.
  final Widget? placeholder;

  /// Tests have no network or cache plugin: show a plain placeholder instead.
  @visibleForTesting
  static bool testMode = false;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tint = Theme.of(context).colorScheme.primary.withValues(alpha: 0.10);
    if (testMode) return ColoredBox(key: ValueKey(url), color: tint);
    final waiting = placeholder ?? ColoredBox(color: tint);
    final broken =
        placeholder ??
        ColoredBox(
          color: tint,
          child: const Center(child: Icon(Icons.broken_image_outlined)),
        );
    final signed = ref.watch(
      signedMediaUrlProvider((
        url: url,
        width: square ?? fitWidth,
        square: square != null,
        face: face,
      )),
    );
    return switch (signed) {
      AsyncData(:final value?) => CachedNetworkImage(
        imageUrl: value,
        fit: fit,
        fadeInDuration: AppMotion.calm,
        placeholder: (_, _) => waiting,
        errorWidget: (_, _, _) => broken,
      ),
      AsyncData() || AsyncError() => broken,
      _ => waiting,
    };
  }
}
