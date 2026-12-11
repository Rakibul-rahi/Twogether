import 'package:flutter/services.dart' show appFlavor;

/// Which backend this build talks to. Normally set by the build flavor:
///   flutter run --flavor dev      (Android; iOS once its schemes exist)
/// A build without a flavor can use `--dart-define=APP_ENV=dev`. Production is the default so a
/// release build can never end up on dev by accident.
enum AppEnv {
  dev,
  prod;

  static AppEnv fromName(String name) => switch (name) {
        'dev' => AppEnv.dev,
        'prod' => AppEnv.prod,
        _ => throw ArgumentError.value(name, 'APP_ENV / flavor', 'must be "dev" or "prod"'),
      };

  bool get isProd => this == AppEnv.prod;
}

/// The flavor is authoritative. If `APP_ENV` is also given it must agree, so a dev flavor can never run
/// with production Dart settings (or the other way round).
AppEnv resolveAppEnv({required String? flavor, required String define}) {
  if (flavor != null && flavor.isNotEmpty) {
    final env = AppEnv.fromName(flavor);
    if (define.isNotEmpty && AppEnv.fromName(define) != env) {
      throw StateError('Build flavor "$flavor" contradicts --dart-define=APP_ENV=$define. Drop the define.');
    }
    return env;
  }
  return AppEnv.fromName(define.isEmpty ? 'prod' : define);
}

final AppEnv appEnv = resolveAppEnv(flavor: appFlavor, define: const String.fromEnvironment('APP_ENV'));
