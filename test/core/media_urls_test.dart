import 'package:couple/core/backend/backend_client.dart';
import 'package:couple/core/backend/cloudinary_upload.dart';
import 'package:couple/core/backend/media_urls.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers `/media/urls` like the Worker: a fake signed URL per item, null for anything in [refused].
class _Backend extends Fake implements BackendClient {
  final calls = <Map<String, Object?>>[];
  Set<String> refused = {};
  Object? failWith;

  @override
  Future<Map<String, dynamic>> post(
    String path,
    Map<String, Object?> body,
  ) async {
    expect(path, '/media/urls');
    calls.add(body);
    if (failWith != null) throw failWith!;
    final items = (body['items'] as List).cast<Map<String, Object?>>();
    return {
      'urls': [
        for (final i in items)
          refused.contains(i['url'])
              ? null
              : 'signed:${i['url']}@${i['width']}${i['square'] == true ? 'sq' : ''}',
      ],
    };
  }
}

const _a =
    'https://res.cloudinary.com/demo/image/authenticated/v1/couples/c1/albums/a1/p1.jpg';
const _b =
    'https://res.cloudinary.com/demo/image/authenticated/v1/couples/c1/albums/a1/p2.jpg';
MediaRequest _req(String url, {int? width, bool square = false}) =>
    (url: url, width: width, square: square, face: false);

void main() {
  late _Backend backend;
  late MediaUrlSigner signer;
  setUp(() {
    backend = _Backend();
    signer = MediaUrlSigner(backend, 'c1', batchDelay: Duration.zero);
  });

  test(
    'pictures asked for together go to the Worker in one call, with the couple',
    () async {
      final out = await Future.wait([
        signer.sign(_req(_a, width: 400, square: true)),
        signer.sign(_req(_b)),
      ]);
      expect(out, ['signed:$_a@400sq', 'signed:$_b@null']);
      expect(backend.calls, hasLength(1));
      expect(backend.calls.single['coupleId'], 'c1');
      expect(backend.calls.single['items'], [
        {'url': _a, 'width': 400, 'square': true, 'face': false},
        {'url': _b, 'square': false, 'face': false},
      ]);
    },
  );

  test('a signed URL is asked for once, then reused', () async {
    await signer.sign(_req(_a, width: 400));
    await signer.sign(_req(_a, width: 400));
    expect(backend.calls, hasLength(1));
    await signer.sign(_req(_a, width: 800)); // another size is another URL
    expect(backend.calls, hasLength(2));
  });

  test(
    'more than the Worker takes at once is split into several calls',
    () async {
      await Future.wait([
        for (var i = 0; i < 130; i++) signer.sign(_req(_a, width: i + 1)),
      ]);
      expect(backend.calls.map((c) => (c['items'] as List).length), [
        60,
        60,
        10,
      ]);
    },
  );

  test('a refused picture is null; a failure is not kept, so the next try asks again', () async {
    backend.refused = {_b};
    expect(await signer.sign(_req(_b)), isNull);

    backend.failWith = const BackendException('down', statusCode: 503);
    await expectLater(signer.sign(_req(_a)), throwsA(isA<BackendException>()));
    backend.failWith = null;
    expect(await signer.sign(_req(_a)), 'signed:$_a@null');
  });

  test('unpaired: no couple is sent (the Worker then allows only your own profile photo)', () async {
    final unpaired = MediaUrlSigner(backend, null, batchDelay: Duration.zero);
    await unpaired.sign(_req(_a));
    expect(backend.calls.single.containsKey('coupleId'), isFalse);
  });

  test('anything that is not Cloudinary media is left as it is', () async {
    expect(
      await signer.sign(_req('https://example.com/a.jpg')),
      'https://example.com/a.jpg',
    );
    expect(backend.calls, isEmpty);
  });

  test(
    'uploads keep the locator, never the signed URL Cloudinary answers with',
    () {
      expect(
        unsignedLocator(
          'https://res.cloudinary.com/demo/image/authenticated/s--Ab12_Cd-34567890--/v1712/couples/c1/moments/m1/media.jpg',
        ),
        'https://res.cloudinary.com/demo/image/authenticated/v1712/couples/c1/moments/m1/media.jpg',
      );
      expect(unsignedLocator(_a), _a);
    },
  );
}
