import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/profile/application/profile_providers.dart';
import 'backend_client.dart';

/// One picture a screen wants to show: the locator a document stores, and the size it needs. [width] is rounded
/// up by the Worker to a few shared sizes; [square] crops (on a face if [face]). Videos ignore the size.
typedef MediaRequest = ({String url, int? width, bool square, bool face});

/// Media is private (Cloudinary `authenticated` delivery): documents hold an unsigned locator that shows
/// nothing by itself. This turns locators into viewable, signed URLs through the Worker, which checks that
/// the caller may see each one. Requests made in the same moment go out as one call, and every answer is kept
/// for as long as this object lives (one per signed-in couple), since a signed URL doesn't change.
class MediaUrlSigner {
  MediaUrlSigner(
    this._backend,
    this._coupleId, {
    this.batchDelay = const Duration(milliseconds: 20),
  });

  final BackendClient _backend;
  final String? _coupleId;
  final Duration batchDelay;

  static const _maxPerCall = 60; // the Worker's limit

  final _cache = <MediaRequest, Future<String?>>{};
  final _queue = <(MediaRequest, Completer<String?>)>[];
  Timer? _timer;

  /// A viewable URL for [request], or null if the Worker says the caller may not see it. Throws if the Worker
  /// can't be reached; a later call tries again.
  Future<String?> sign(MediaRequest request) {
    // Not ours to sign.
    if (!isCloudinaryUrl(request.url)) return Future.value(request.url);
    final cached = _cache[request];
    if (cached != null) return cached;
    final completer = Completer<String?>();
    _queue.add((request, completer));
    _timer ??= Timer(batchDelay, _flush);
    final future = completer.future;
    _cache[request] = future;
    future.catchError((Object _) {
      _cache.remove(request); // failures are not kept
      return null;
    });
    return future;
  }

  Future<void> _flush() async {
    _timer = null;
    final batch = List.of(_queue);
    _queue.clear();
    for (var i = 0; i < batch.length; i += _maxPerCall) {
      final part = batch.sublist(
        i,
        i + _maxPerCall > batch.length ? batch.length : i + _maxPerCall,
      );
      try {
        final res = await _backend.post('/media/urls', {
          'coupleId': ?_coupleId,
          'items': [
            for (final (r, _) in part)
              {
                'url': r.url,
                'width': ?r.width,
                'square': r.square,
                'face': r.face,
              },
          ],
        });
        final urls = (res['urls'] as List?) ?? const [];
        for (var j = 0; j < part.length; j++) {
          part[j].$2.complete(j < urls.length ? urls[j] as String? : null);
        }
      } catch (e, st) {
        debugPrint('Signing media URLs failed: $e');
        for (final (_, c) in part) {
          c.completeError(e, st);
        }
      }
    }
  }
}

/// True for a Cloudinary delivery URL (signed or not).
bool isCloudinaryUrl(String url) =>
    url.startsWith('https://res.cloudinary.com/');

/// The signer for the signed-in couple (a fresh one, with an empty cache, whenever the couple changes).
final mediaUrlSignerProvider = Provider<MediaUrlSigner>(
  (ref) => MediaUrlSigner(
    ref.watch(backendProvider),
    ref.watch(currentCoupleIdProvider),
  ),
);

/// A viewable URL for one picture (null: not allowed). Riverpod retries a failed request on its own.
final signedMediaUrlProvider = FutureProvider.autoDispose
    .family<String?, MediaRequest>(
      (ref, request) => ref.watch(mediaUrlSignerProvider).sign(request),
    );
