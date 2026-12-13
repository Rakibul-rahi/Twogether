/// What the home-screen widget shows: a doodle the partner sent, or a photo you pinned.
enum WidgetContentKind { doodle, photo }

class WidgetContent {
  const WidgetContent({
    required this.kind,
    required this.imageUrl,
    required this.at,
    this.fallbackUrl,
    this.caption = '',
    this.from = '',
  });

  final WidgetContentKind kind;
  final String imageUrl;

  /// Tried when [imageUrl] (a resized copy) can't be downloaded.
  final String? fallbackUrl;

  /// When the partner sent the doodle / when you pinned the photo. The newest wins.
  final DateTime at;
  final String caption;

  /// First name of who it is from ("" for your own pinned photo of yourself is never needed).
  final String from;
}

/// A new doodle replaces the widget at once; pinning a photo replaces it too. So: the newest of the two.
WidgetContent? chooseWidgetContent(
  WidgetContent? doodle,
  WidgetContent? pinned,
) {
  if (doodle == null) return pinned;
  if (pinned == null) return doodle;
  return pinned.at.isAfter(doodle.at) ? pinned : doodle;
}
