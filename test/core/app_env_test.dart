import 'package:couple/core/config/app_env.dart';
import 'package:couple/core/config/firebase_env.dart';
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

  group('resolveAppEnv', () {
    test('defaults to prod with no flavor and no define', () {
      expect(resolveAppEnv(flavor: null, define: ''), AppEnv.prod);
      expect(resolveAppEnv(flavor: '', define: ''), AppEnv.prod);
      expect(appEnv, AppEnv.prod); // tests run without a flavor
    });

    test('the flavor decides', () {
      expect(resolveAppEnv(flavor: 'dev', define: ''), AppEnv.dev);
      expect(resolveAppEnv(flavor: 'prod', define: ''), AppEnv.prod);
    });

    test('APP_ENV works without a flavor', () {
      expect(resolveAppEnv(flavor: null, define: 'dev'), AppEnv.dev);
    });

    test('a flavor and an APP_ENV that disagree are refused, in both directions', () {
      expect(() => resolveAppEnv(flavor: 'dev', define: 'prod'), throwsStateError);
      expect(() => resolveAppEnv(flavor: 'prod', define: 'dev'), throwsStateError);
      expect(resolveAppEnv(flavor: 'dev', define: 'dev'), AppEnv.dev); // agreeing is fine
    });

    test('unknown names are refused', () {
      expect(() => resolveAppEnv(flavor: 'staging', define: ''), throwsArgumentError);
      expect(() => resolveAppEnv(flavor: null, define: 'qa'), throwsArgumentError);
    });
  });

  group('checkFirebaseProject', () {
    test('passes when the projects match', () {
      expect(() => checkFirebaseProject(expected: 'couple-a988a', actual: 'couple-a988a'), returnsNormally);
    });

    test('refuses a dev/prod mix-up in either direction', () {
      expect(() => checkFirebaseProject(expected: 'couple-dev-j9ul6', actual: 'couple-a988a'), throwsStateError);
      expect(() => checkFirebaseProject(expected: 'couple-a988a', actual: 'couple-dev-j9ul6'), throwsStateError);
    });
  });
}
