import 'package:couple/features/calls/application/latest_value.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a listener that starts late still gets the latest value, then the new ones', () async {
    final v = LatestValue<String>();
    v.add('first');
    v.add('stream-before-anyone-listened');
    final got = <String>[];
    final sub = v.stream.listen(got.add);
    await Future<void>.delayed(Duration.zero);
    expect(got, ['stream-before-anyone-listened']);
    v.add('again');
    v.add('again'); // the same value announced again is delivered again
    await Future<void>.delayed(Duration.zero);
    expect(got, ['stream-before-anyone-listened', 'again', 'again']);
    await sub.cancel();
  });

  test(
    'nothing is delivered before the first value; two listeners both get it',
    () async {
      final v = LatestValue<int>();
      final a = <int>[], b = <int>[];
      final sa = v.stream.listen(a.add);
      await Future<void>.delayed(Duration.zero);
      expect(a, isEmpty);
      v.add(7);
      final sb = v.stream.listen(b.add);
      await Future<void>.delayed(Duration.zero);
      expect(a, [7]);
      expect(b, [7]);
      await sa.cancel();
      await sb.cancel();
    },
  );

  test('closing ends the listeners; adding afterwards is harmless', () async {
    final v = LatestValue<int>();
    var done = false;
    v.stream.listen((_) {}, onDone: () => done = true);
    await v.close();
    await Future<void>.delayed(Duration.zero);
    expect(done, isTrue);
    v.add(1);
    final late = <int>[];
    v.stream.listen(late.add);
    await Future<void>.delayed(Duration.zero);
    expect(late, [1]); // a late listener still sees what the call last had
  });
}
