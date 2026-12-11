// PLACEHOLDER: the dev Firebase project does not exist yet.
//
// Once it does, this file is overwritten by the FlutterFire CLI (same class name, so nothing else changes):
//   flutterfire configure --project=<dev-project-id> --out=lib/firebase_options_dev.dart \
//     --platforms=android,ios --android-package-name=<dev package id> --ios-bundle-id=<dev bundle id> --yes
// See docs/ENVIRONMENTS.md. Until then a dev build shows the "Firebase is not configured" screen.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => throw UnsupportedError(
        'The dev Firebase project is not set up yet. See docs/ENVIRONMENTS.md '
        '(then run flutterfire configure --out=lib/firebase_options_dev.dart).',
      );
}
