/// Which backend this build talks to. Chosen at build time:
///   flutter run --dart-define=APP_ENV=dev
/// Production is the default so release builds can never end up on dev by accident.
enum AppEnv {
  dev,
  prod;

  static AppEnv fromName(String name) => switch (name) {
        'dev' => AppEnv.dev,
        'prod' => AppEnv.prod,
        _ => throw ArgumentError.value(name, 'APP_ENV', 'must be "dev" or "prod"'),
      };

  bool get isProd => this == AppEnv.prod;
}

final AppEnv appEnv = AppEnv.fromName(const String.fromEnvironment('APP_ENV', defaultValue: 'prod'));
