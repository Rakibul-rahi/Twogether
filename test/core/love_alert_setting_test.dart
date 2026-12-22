import 'package:couple/core/notifications/love_alert.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'love vibration and sound are on until turned off, and stay off',
    () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(await c.read(loveAlertEnabledProvider.future), isTrue);

      await c.read(loveAlertEnabledProvider.notifier).setEnabled(false);
      expect(c.read(loveAlertEnabledProvider).value, isFalse);

      final again = ProviderContainer();
      addTearDown(again.dispose);
      expect(await again.read(loveAlertEnabledProvider.future), isFalse);
    },
  );
}
