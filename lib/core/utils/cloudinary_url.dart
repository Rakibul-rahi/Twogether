/// A smaller, smarter copy of a Cloudinary image: cropped to a square of [size] px, auto quality and
/// format. Saves a lot of mobile data in grids. Non-Cloudinary or non-image URLs come back unchanged.
/// [face] centres the crop on a face if there is one (for profile photos).
String cloudinarySquare(String url, int size, {bool face = false}) {
  const marker = '/image/upload/';
  final i = url.indexOf(marker);
  if (i < 0 || !url.contains('res.cloudinary.com')) return url;
  final head = url.substring(0, i + marker.length), tail = url.substring(i + marker.length);
  return '${head}c_fill,${face ? 'g_face,' : ''}w_$size,h_$size,q_auto,f_auto/$tail';
}

/// Same idea for a screen-sized view that keeps the photo's own proportions.
String cloudinaryFit(String url, int width) {
  const marker = '/image/upload/';
  final i = url.indexOf(marker);
  if (i < 0 || !url.contains('res.cloudinary.com')) return url;
  final head = url.substring(0, i + marker.length), tail = url.substring(i + marker.length);
  return '${head}c_limit,w_$width,q_auto,f_auto/$tail';
}
