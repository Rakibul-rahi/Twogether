// Firebase DEV project (couple-dev-j9ul6). Generated from `firebase apps:sdkconfig` (public client config, not secrets).
// Regenerate with `flutterfire configure --out=lib/firebase_options_dev.dart` only after backing up
// google-services.json: that command also writes android/app/google-services.json (the PROD file).
// See docs/ENVIRONMENTS.md.
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with your Firebase apps.
///
/// Example:
/// ```dart
/// import 'firebase_options.dart';
/// // ...
/// await Firebase.initializeApp(
///   options: DefaultFirebaseOptions.currentPlatform,
/// );
/// ```
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions have not been configured for web - '
        'you can reconfigure this by running the FlutterFire CLI again.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for macos - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyC15IRwpGDIBifk_AOEW4mUguGk6hFIZIQ',
    appId: '1:203397299488:android:e3c39d59dcebd451346b45',
    messagingSenderId: '203397299488',
    projectId: 'couple-dev-j9ul6',
    storageBucket: 'couple-dev-j9ul6.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyBIA8Ipw2FUXn4Yh4S8VJVBA95ioXwXsfo',
    appId: '1:203397299488:ios:0bfccf31969fc1d5346b45',
    messagingSenderId: '203397299488',
    projectId: 'couple-dev-j9ul6',
    storageBucket: 'couple-dev-j9ul6.firebasestorage.app',
    iosBundleId: 'com.couple.couple.dev',
  );
}
