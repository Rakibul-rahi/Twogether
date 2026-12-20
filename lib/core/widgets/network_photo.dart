import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/cloudinary_url.dart';

/// A network photo that fades in over a soft tinted placeholder. Grids ask for a small square
/// ([square]); if that resized version can't be delivered it falls back to the original.
class NetworkPhoto extends StatelessWidget {
  const NetworkPhoto({super.key, required this.url, this.square, this.fit = BoxFit.cover, this.fitWidth, this.face = false, this.placeholder});

  final String url;

  /// Pixel size of a cropped square thumbnail (e.g. 400), or null for the full image.
  final int? square;

  /// For full-screen viewing: limits the width, keeps proportions.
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
  Widget build(BuildContext context) {
    final tint = Theme.of(context).colorScheme.primary.withValues(alpha: 0.10);
    if (testMode) return ColoredBox(key: ValueKey(url), color: tint);
    final resized = square != null ? cloudinarySquare(url, square!, face: face) : (fitWidth != null ? cloudinaryFit(url, fitWidth!) : url);
    Widget image(String u, {Widget Function(BuildContext, String, Object)? onError}) => CachedNetworkImage(
          imageUrl: u,
          fit: fit,
          fadeInDuration: AppMotion.calm,
          placeholder: (_, _) => placeholder ?? ColoredBox(color: tint),
          errorWidget: onError ?? (_, _, _) => placeholder ?? ColoredBox(color: tint, child: const Center(child: Icon(Icons.broken_image_outlined))),
        );
    if (resized == url) return image(url);
    return image(resized, onError: (_, _, _) => image(url));
  }
}
