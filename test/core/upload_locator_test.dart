// Media is private: documents must store the unsigned locator, never Cloudinary's signed `secure_url`
// (the Firestore rules refuse it). Moments once read `secure_url` directly and could not be shared.
import 'dart:io';

import 'package:couple/core/backend/cloudinary_upload.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test("only the shared upload helper reads Cloudinary's secure_url", () {
    final offenders = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            !f.path
                .replaceAll(r'\', '/')
                .endsWith('core/backend/cloudinary_upload.dart') &&
            f.readAsStringSync().contains("'secure_url'"))
          f.path,
    ];
    expect(offenders, isEmpty, reason: 'use uploadSigned()');
  });

  test('a signed moment URL becomes the locator the moment rules accept', () {
    const signed =
        'https://res.cloudinary.com/demo/image/authenticated/s--AbC12_-x--/v1734/couples/c1/moments/m1/media.jpg';
    final locator = unsignedLocator(signed);
    expect(
      locator,
      'https://res.cloudinary.com/demo/image/authenticated/v1734/couples/c1/moments/m1/media.jpg',
    );
    // The same pattern as firebase/firestore.rules (moments create).
    final rule = RegExp(
      r'^https://res[.]cloudinary[.]com/[^/]+/(image|video)/(upload|authenticated)/(v[0-9]+/)?couples/c1/moments/m1/media([.][A-Za-z0-9]+)?$',
    );
    expect(rule.hasMatch(locator), isTrue);
    expect(rule.hasMatch(signed), isFalse);
  });
}
