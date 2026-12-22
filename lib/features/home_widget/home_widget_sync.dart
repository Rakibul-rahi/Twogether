import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

import '../../core/backend/media_urls.dart';
import '../couple/application/couple_providers.dart';
import '../doodle/application/doodle_providers.dart';
import '../moments/application/moments_providers.dart';
import '../moments/domain/moment.dart';
import 'pinned_photo.dart';
import 'widget_content.dart';

/// Must match the App Group configured for the iOS widget extension.
const _iOSAppGroup = 'group.com.couple.couple';
// Fully qualified: the dev flavor's application id (com.twogether.app.dev) differs from the package the
// provider class lives in, so the plugin's default lookup would fail silently and the widget never redraw.
const _androidProvider = 'com.couple.couple.CoupleWidgetProvider';
const _iOSWidget = 'CoupleWidget';

/// How the app hands data to the platform widget (a seam so tests don't need the plugin).
abstract interface class WidgetBridge {
  Future<void> save(Map<String, String> data);
  Future<void> refresh();
}

class PluginWidgetBridge implements WidgetBridge {
  @override
  Future<void> save(Map<String, String> data) async {
    await HomeWidget.setAppGroupId(_iOSAppGroup);
    await Future.wait([
      for (final e in data.entries)
        HomeWidget.saveWidgetData<String>(e.key, e.value),
    ]);
  }

  @override
  Future<void> refresh() => HomeWidget.updateWidget(
    qualifiedAndroidName: _androidProvider,
    iOSName: _iOSWidget,
  );
}

final widgetBridgeProvider = Provider<WidgetBridge>(
  (ref) => PluginWidgetBridge(),
);

/// Downloads an image and returns the path of the local file (the widget can only read files).
typedef ImageFetcher = Future<String?> Function(String url);

/// Signs a picture's locator at widget size (widgets must stay small), then downloads it. Null if either fails.
final widgetImageFetcherProvider = Provider<ImageFetcher>((ref) {
  final signer = ref.watch(mediaUrlSignerProvider);
  return (locator) async {
    try {
      final url = await signer.sign((
        url: locator,
        width: 900,
        square: false,
        face: false,
      ));
      return url == null ? null : await downloadWidgetImage(url);
    } catch (_) {
      return null;
    }
  };
});

/// Saves [url] into the app's cache folder (reusing it if already there) and removes older widget
/// pictures, so only the current one is kept.
Future<String?> downloadWidgetImage(String url) async {
  try {
    final dir = Directory.systemTemp;
    final name =
        'widget_image_${url.hashCode.toUnsigned(32).toRadixString(16)}';
    final file = File('${dir.path}/$name');
    if (!file.existsSync() || file.lengthSync() == 0) {
      final res = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 30));
      if (res.statusCode != 200 || res.bodyBytes.isEmpty) return null;
      await file.writeAsBytes(res.bodyBytes, flush: true);
    }
    for (final f in dir.listSync()) {
      if (f is File &&
          f.uri.pathSegments.last.startsWith('widget_image_') &&
          f.path != file.path) {
        try {
          f.deleteSync();
        } catch (_) {}
      }
    }
    return file.path;
  } catch (_) {
    return null;
  }
}

/// The doodle the partner sent me, as widget content.
final partnerDoodleContentProvider = Provider<WidgetContent?>((ref) {
  final d = ref.watch(partnerDoodleProvider).value;
  final at = d?.createdAt;
  if (d == null || at == null) return null;
  return WidgetContent(
    kind: WidgetContentKind.doodle,
    imageUrl: d.mediaUrl,
    at: at,
    caption: d.caption ?? '',
    from: ref.watch(partnerProfileProvider).value?.firstName ?? '',
  );
});

/// The partner's latest moment, as widget content: photos only (the widget can't play a video, so a newer video
/// leaves the widget as it is). Uses the same listener as Home's latest-moment card: no extra reads.
final partnerMomentContentProvider = Provider<WidgetContent?>((ref) {
  final m = ref.watch(latestPartnerMomentProvider).value;
  final at = m?.createdAt;
  if (m == null ||
      at == null ||
      m.type != MomentType.photo ||
      m.mediaUrl.isEmpty) {
    return null;
  }
  return WidgetContent(
    kind: WidgetContentKind.moment,
    imageUrl: m.mediaUrl,
    at: at,
    caption: m.caption?.trim() ?? '',
    from: ref.watch(partnerProfileProvider).value?.firstName ?? '',
  );
});

/// What the widget should show right now (null: no picture, just names and the countdown).
final widgetContentProvider = Provider<WidgetContent?>((ref) {
  if (ref.watch(partnerIdProvider) == null) {
    return null; // unpaired: nothing to show
  }
  return chooseWidgetContent([
    ref.watch(partnerDoodleContentProvider),
    ref.watch(partnerMomentContentProvider),
    ref.watch(pinnedPhotoProvider),
  ]);
});

/// Writes everything the widget draws, then asks it to redraw. [isCancelled] lets a newer sync
/// supersede this one while the image downloads.
Future<void> syncWidget({
  required WidgetBridge bridge,
  required ImageFetcher fetchImage,
  required WidgetContent? content,
  required String partnerName,
  required String countdown,
  bool Function()? isCancelled,
}) async {
  final path = content == null ? null : await fetchImage(content.imageUrl);
  if (isCancelled?.call() ?? false) return;
  final showPicture = content != null && path != null;
  // A failed download must not wipe the picture the widget already shows: update the text only.
  final keepPicture = content != null && path == null;
  await bridge.save({
    'partner_name': partnerName,
    'visit_countdown': countdown,
    if (!keepPicture) ...{
      'widget_kind': showPicture ? content.kind.name : '',
      'widget_image_path': showPicture ? path : '',
      'widget_caption': showPicture ? content.caption : '',
      'widget_from': showPicture ? content.from : '',
    },
  });
  await bridge.refresh();
  if (keepPicture) throw const WidgetImageUnavailable();
}

/// The picture could not be downloaded (the widget kept what it had); the caller may retry.
class WidgetImageUnavailable implements Exception {
  const WidgetImageUnavailable();
}

String visitCountdown(DateTime? visit, DateTime now) {
  final days = visit?.difference(now).inDays;
  if (days == null || days < 0) return 'Set your next visit';
  if (days == 0) return 'Together today';
  return '$days days until we meet';
}

/// Keeps the home-screen widget in step with the app: partner name, visit countdown and the
/// doodle, moment or pinned photo it shows.
final homeWidgetSyncProvider = Provider<void>((ref) {
  final partner = ref.watch(partnerProfileProvider).value;
  final couple = ref.watch(currentCoupleProvider).value;
  final content = ref.watch(widgetContentProvider);
  var cancelled = false;
  Timer? retry;
  ref.onDispose(() {
    cancelled = true;
    retry?.cancel();
  });

  // Coming back to the app re-syncs: the widget is only written while the app is running, so a
  // doodle that arrived while it was closed shows up as soon as it is opened again.
  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(lifecycle.dispose);

  final bridge = ref.read(widgetBridgeProvider);
  final fetchImage = ref.read(widgetImageFetcherProvider);
  final name = partner?.firstName ?? 'Your partner';
  final countdown = visitCountdown(couple?.nextVisitAt, DateTime.now());

  Future<void> run(int attempt) async {
    try {
      await syncWidget(
        bridge: bridge,
        fetchImage: fetchImage,
        content: content,
        partnerName: name,
        countdown: countdown,
        isCancelled: () => cancelled,
      );
    } on WidgetImageUnavailable {
      if (attempt < 3 && !cancelled) {
        retry = Timer(
          Duration(seconds: 15 * (attempt + 1)),
          () => run(attempt + 1),
        );
      }
    } catch (_) {}
  }

  run(0);
});
