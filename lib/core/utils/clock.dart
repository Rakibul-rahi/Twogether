import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ticks every 30 seconds so clocks and countdowns stay fresh.
final clockProvider = StreamProvider<DateTime>((ref) async* {
  yield DateTime.now();
  yield* Stream.periodic(const Duration(seconds: 30), (_) => DateTime.now());
});
