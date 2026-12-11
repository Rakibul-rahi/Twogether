import 'package:couple/core/config/app_env.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppEnv.fromName accepts dev and prod only', () {
    expect(AppEnv.fromName('dev'), AppEnv.dev);
    expect(AppEnv.fromName('prod'), AppEnv.prod);
    expect(() => AppEnv.fromName('staging'), throwsArgumentError);
    expect(() => AppEnv.fromName(''), throwsArgumentError);
  });

  test('only prod counts as production', () {
    expect(AppEnv.prod.isProd, isTrue);
    expect(AppEnv.dev.isProd, isFalse);
  });

  test('defaults to prod when no APP_ENV is defined', () {
    expect(appEnv, AppEnv.prod);
  });
}
