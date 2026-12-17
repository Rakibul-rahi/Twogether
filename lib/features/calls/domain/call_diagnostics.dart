/// What WebRTC knows about a call's connection, for finding out why one doesn't connect. Shown on the call
/// screen in dev builds only. Nothing here holds addresses or other personal data: only counts and kinds.
class CallDiagnostics {
  const CallDiagnostics({
    this.iceState = '-',
    this.connectionState = '-',
    this.gathering = '-',
    this.local = const {},
    this.remote = const {},
    this.pairs = const PairCounts(),
    this.selectedPath,
    this.relayOnly = false,
  });

  /// ICE connection state, peer connection state and gathering state, in WebRTC's own words without prefix.
  final String iceState;
  final String connectionState;
  final String gathering;

  /// How many candidates of each kind (host, srflx, relay, prflx) this phone found / received from the partner.
  final Map<String, int> local;
  final Map<String, int> remote;

  /// The connectivity checks between candidate pairs.
  final PairCounts pairs;

  /// The pair the call is using, like `relay ↔ srflx`, once one is chosen.
  final String? selectedPath;

  /// This call was told to use the relay only (the dev switch).
  final bool relayOnly;

  CallDiagnostics copyWith({
    String? iceState,
    String? connectionState,
    String? gathering,
    Map<String, int>? local,
    Map<String, int>? remote,
    PairCounts? pairs,
    String? selectedPath,
    bool? relayOnly,
  }) => CallDiagnostics(
    iceState: iceState ?? this.iceState,
    connectionState: connectionState ?? this.connectionState,
    gathering: gathering ?? this.gathering,
    local: local ?? this.local,
    remote: remote ?? this.remote,
    pairs: pairs ?? this.pairs,
    selectedPath: selectedPath ?? this.selectedPath,
    relayOnly: relayOnly ?? this.relayOnly,
  );

  static String _kinds(Map<String, int> m) {
    if (m.isEmpty) return 'none';
    const order = ['host', 'srflx', 'relay', 'prflx'];
    final keys = [
      ...order.where(m.containsKey),
      ...m.keys.where((k) => !order.contains(k)),
    ];
    return keys.map((k) => '$k ${m[k]}').join(' · ');
  }

  /// A few short lines for the call screen.
  String get summary => [
    'ICE $iceState · call $connectionState · gathering $gathering${relayOnly ? ' · RELAY ONLY' : ''}',
    'Mine: ${_kinds(local)}',
    'Theirs: ${_kinds(remote)}',
    'Checks: ${pairs.total} (${pairs.succeeded} ok · ${pairs.inProgress} trying · ${pairs.waiting} waiting · ${pairs.failed} failed)',
    'Path: ${selectedPath ?? 'none yet'}',
  ].join('\n');
}

/// Connectivity checks by outcome.
class PairCounts {
  const PairCounts({
    this.succeeded = 0,
    this.inProgress = 0,
    this.waiting = 0,
    this.failed = 0,
  });

  final int succeeded;
  final int inProgress;
  final int waiting;
  final int failed;

  int get total => succeeded + inProgress + waiting + failed;
}

final _typ = RegExp(r'\btyp (host|srflx|prflx|relay)\b');

/// The kind of a candidate line (`host`, `srflx`, `prflx` or `relay`), or null if it doesn't say.
String? candidateKind(String candidate) => _typ.firstMatch(candidate)?.group(1);

/// One entry of `RTCPeerConnection.getStats()`, without the plugin's types.
class StatEntry {
  const StatEntry(this.id, this.type, this.values);

  final String id;
  final String type;
  final Map<dynamic, dynamic> values;
}

bool _isTrue(Object? v) => v == true || v == 'true';

/// Reads the connectivity checks and the chosen pair out of `getStats()`. Tolerant on purpose: the plugin's
/// stats differ a little between platforms, and a missing field just means "unknown".
({PairCounts pairs, String? selected}) summarizeStats(List<StatEntry> stats) {
  final kindById = <String, String>{};
  for (final s in stats) {
    if (s.type == 'local-candidate' || s.type == 'remote-candidate') {
      final kind = s.values['candidateType'];
      if (kind is String) kindById[s.id] = kind;
    }
  }
  var ok = 0, trying = 0, waiting = 0, failed = 0;
  String? selected;
  String? selectedId;
  for (final s in stats) {
    if (s.type == 'transport') {
      final id = s.values['selectedCandidatePairId'];
      if (id is String && id.isNotEmpty) selectedId = id;
    }
  }
  for (final s in stats) {
    if (s.type != 'candidate-pair') continue;
    final state = '${s.values['state']}'.toLowerCase();
    switch (state) {
      case 'succeeded':
        ok++;
      case 'in-progress' || 'inprogress':
        trying++;
      case 'waiting' || 'frozen':
        waiting++;
      case 'failed':
        failed++;
    }
    final chosen =
        s.id == selectedId ||
        (selectedId == null &&
            _isTrue(s.values['nominated']) &&
            state == 'succeeded');
    if (chosen) {
      final l = kindById['${s.values['localCandidateId']}'] ?? '?';
      final r = kindById['${s.values['remoteCandidateId']}'] ?? '?';
      selected = '$l ↔ $r';
    }
  }
  return (
    pairs: PairCounts(
      succeeded: ok,
      inProgress: trying,
      waiting: waiting,
      failed: failed,
    ),
    selected: selected,
  );
}
