/// What the home-screen widget shows: a doodle or a photo moment the partner sent, or a photo you pinned.
/// (The Android widget draws a doodle on paper and anything else as a full-bleed photo.)
enum WidgetContentKind { doodle, moment, photo }

class WidgetContent {
  const WidgetContent({
    required this.kind,
    required this.imageUrl,
    required this.at,
    this.caption = '',
    this.from = '',
  });

  final WidgetContentKind kind;

  /// The picture's stored locator (private media: [widgetImageFetcherProvider] signs it before downloading).
  final String imageUrl;

  /// When the partner sent the doodle or moment / when you pinned the photo. The newest wins.
  final DateTime at;
  final String caption;

  /// First name of who it is from ("" for your own pinned photo of yourself is never needed).
  final String from;
}

/// A new doodle or moment from the partner replaces the widget at once; pinning a photo replaces it too. So:
/// the newest of them (on a tie, the one listed first).
WidgetContent? chooseWidgetContent(Iterable<WidgetContent?> options) {
  WidgetContent? newest;
  for (final o in options) {
    if (o != null && (newest == null || o.at.isAfter(newest.at))) newest = o;
  }
  return newest;
}
