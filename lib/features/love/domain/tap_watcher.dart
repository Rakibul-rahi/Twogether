/// A "thinking of you" tap as stored: who sent it and when (null while the server time is pending).
class TapRecord {
  const TapRecord(this.id, this.fromUid, this.createdAt);

  final String id;
  final String fromUid;
  final DateTime? createdAt;
}

/// Turns the stream of "latest taps" snapshots into the taps that are genuinely new from the
/// partner. The first snapshot only sets the baseline (old taps never ring), taps still waiting
/// for a server time are skipped until they settle, and anything older than [maxAge] is ignored
/// (a stale cache must not replay an old tap at app start).
class TapWatcher {
  TapWatcher({required this.partnerUid, this.maxAge = const Duration(minutes: 5), DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final String partnerUid;
  final Duration maxAge;
  final DateTime Function() _now;

  bool _baselineSet = false;
  String? _lastSeenId;

  /// [latestFirst]: the newest few taps, newest first. Returns the id of a new partner tap, or null.
  String? consume(List<TapRecord> latestFirst) {
    final settled = latestFirst.where((t) => t.createdAt != null).toList();
    if (!_baselineSet) {
      _baselineSet = true;
      _lastSeenId = settled.firstOrNull?.id;
      return null;
    }
    final fresh = <TapRecord>[];
    for (final t in settled) {
      if (t.id == _lastSeenId) break;
      fresh.add(t);
    }
    if (fresh.isEmpty) return null;
    _lastSeenId = fresh.first.id;
    final now = _now();
    for (final t in fresh) {
      if (t.fromUid == partnerUid && now.difference(t.createdAt!) < maxAge) return t.id;
    }
    return null;
  }
}
