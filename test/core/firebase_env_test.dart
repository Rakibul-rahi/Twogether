import 'package:couple/firebase_options.dart' as prod;
import 'package:couple/firebase_options_dev.dart' as dev;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('dev and prod Firebase options never share a project, app or key', () {
    for (final (d, p) in [
      (dev.DefaultFirebaseOptions.android, prod.DefaultFirebaseOptions.android),
      (dev.DefaultFirebaseOptions.ios, prod.DefaultFirebaseOptions.ios),
    ]) {
      expect(p.projectId, 'couple-a988a');
      expect(d.projectId, 'couple-dev-j9ul6');
      expect(d.projectId, isNot(p.projectId));
      expect(d.appId, isNot(p.appId));
      expect(d.apiKey, isNot(p.apiKey));
      expect(d.messagingSenderId, isNot(p.messagingSenderId));
      expect(d.storageBucket, startsWith('couple-dev-j9ul6.'));
    }
  });

  test('dev apps use the .dev identifiers', () {
    expect(dev.DefaultFirebaseOptions.ios.iosBundleId, 'com.twogether.app.dev');
    expect(dev.DefaultFirebaseOptions.android.appId, contains(':android:'));
    expect(dev.DefaultFirebaseOptions.ios.appId, contains(':ios:'));
  });
}
