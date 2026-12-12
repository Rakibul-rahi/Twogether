import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/analytics/analytics.dart';
import '../../core/utils/cloudinary_url.dart';
import 'widget_content.dart';

const _kUrl = 'widget_pin_url', _kCaption = 'widget_pin_caption', _kFrom = 'widget_pin_from', _kAt = 'widget_pin_at';

/// The photo you chose to show on your widget. Stored on this phone only (the widget is per device).
class PinnedPhoto extends Notifier<WidgetContent?> {
  @override
  WidgetContent? build() {
    _load();
    return null;
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final url = p.getString(_kUrl), at = p.getInt(_kAt);
    if (url == null || at == null) return;
    state = WidgetContent(
      kind: WidgetContentKind.photo,
      imageUrl: url,
      at: DateTime.fromMillisecondsSinceEpoch(at),
      caption: p.getString(_kCaption) ?? '',
      from: p.getString(_kFrom) ?? '',
    );
  }

  /// Shows [url] (a Cloudinary photo) on the widget until something newer arrives or you pin another.
  Future<void> pin({required String url, String? caption, String from = ''}) async {
    final content = WidgetContent(
      kind: WidgetContentKind.photo,
      imageUrl: cloudinaryFit(url, 900), // widgets must stay small
      at: DateTime.now(),
      caption: caption?.trim() ?? '',
      from: from,
    );
    state = content;
    final p = await SharedPreferences.getInstance();
    await p.setString(_kUrl, content.imageUrl);
    await p.setString(_kCaption, content.caption);
    await p.setString(_kFrom, content.from);
    await p.setInt(_kAt, content.at.millisecondsSinceEpoch);
    try {
      ref.read(analyticsProvider).widgetPhotoPinned();
    } catch (e) {
      debugPrint('analytics unavailable: $e');
    }
  }
}

final pinnedPhotoProvider = NotifierProvider<PinnedPhoto, WidgetContent?>(PinnedPhoto.new);
