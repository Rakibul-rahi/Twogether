import 'dart:async';

import 'package:couple/core/utils/clock.dart';
import 'package:couple/features/together/application/together_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('todayKeyProvider rolls over at UTC midnight while the app stays open', () async {
    final clock = StreamController<DateTime>();
    final container = ProviderContainer(
      overrides: [clockProvider.overrideWith((ref) => clock.stream)],
    );
    addTearDown(() {
      container.dispose();
      clock.close();
    });

    final keys = <String>[];
    container.listen(todayKeyProvider, (_, next) => keys.add(next), fireImmediately: true);

    clock.add(DateTime.utc(2026, 12, 11, 23, 59));
    await Future<void>.delayed(Duration.zero);
    expect(container.read(todayKeyProvider), '2026-12-11');

    clock.add(DateTime.utc(2026, 12, 11, 23, 59, 30)); // same day: no notification
    await Future<void>.delayed(Duration.zero);
    clock.add(DateTime.utc(2026, 12, 12, 0, 0, 30));
    await Future<void>.delayed(Duration.zero);

    expect(container.read(todayKeyProvider), '2026-12-12');
    expect(keys.where((k) => k == '2026-12-11').length, lessThanOrEqualTo(2));
    expect(keys.last, '2026-12-12');
  });
}
