import 'package:couple/features/calls/domain/call_diagnostics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('candidate kinds', () {
    test('read from the candidate line', () {
      expect(
        candidateKind(
          'candidate:1 1 udp 2122194687 192.168.0.1 50701 typ host generation 0',
        ),
        'host',
      );
      expect(
        candidateKind(
          'candidate:2 1 udp 16 45.1.2.3 50701 typ srflx raddr 192.168.0.1 rport 50701',
        ),
        'srflx',
      );
      expect(
        candidateKind(
          'candidate:3 1 udp 5 62.1.2.3 63311 typ relay raddr 45.1.2.3 rport 1',
        ),
        'relay',
      );
      expect(candidateKind('candidate:4 1 udp 5 1.2.3.4 9 typ prflx'), 'prflx');
      expect(
        candidateKind(
          'candidate:5 1 tcp 1 127.0.0.1 49021 typ host tcptype passive',
        ),
        'host',
      );
      expect(candidateKind('nonsense'), isNull);
      expect(candidateKind('typhoon relay'), isNull);
    });
  });

  group('reading getStats()', () {
    StatEntry pair(
      String id,
      String state, {
      bool nominated = false,
      String local = 'l1',
      String remote = 'r1',
    }) => StatEntry(id, 'candidate-pair', {
      'state': state,
      'nominated': nominated,
      'localCandidateId': local,
      'remoteCandidateId': remote,
    });
    final candidates = [
      const StatEntry('l1', 'local-candidate', {'candidateType': 'relay'}),
      const StatEntry('l2', 'local-candidate', {'candidateType': 'host'}),
      const StatEntry('r1', 'remote-candidate', {'candidateType': 'srflx'}),
      const StatEntry('r2', 'remote-candidate', {'candidateType': 'relay'}),
    ];

    test('counts the checks by outcome', () {
      final r = summarizeStats([
        ...candidates,
        pair('p1', 'succeeded'),
        pair('p2', 'in-progress'),
        pair('p3', 'in-progress'),
        pair('p4', 'waiting'),
        pair('p5', 'frozen'),
        pair('p6', 'failed'),
        pair('p7', 'failed'),
        pair('p8', 'failed'),
      ]);
      expect(
        (
          r.pairs.succeeded,
          r.pairs.inProgress,
          r.pairs.waiting,
          r.pairs.failed,
          r.pairs.total,
        ),
        (1, 2, 2, 3, 8),
      );
      expect(r.selected, isNull);
    });

    test('the chosen pair comes from the transport', () {
      final r = summarizeStats([
        ...candidates,
        const StatEntry('t1', 'transport', {'selectedCandidatePairId': 'p2'}),
        // p1 is also nominated, but the transport says p2 is the one in use.
        pair('p1', 'succeeded', nominated: true, local: 'l2', remote: 'r2'),
        pair('p2', 'succeeded', local: 'l1', remote: 'r1'),
      ]);
      expect(r.selected, 'relay ↔ srflx');
    });

    test('without a transport entry, a nominated pair that succeeded is the chosen one', () {
      final r = summarizeStats([
        ...candidates,
        pair('p1', 'succeeded', local: 'l2', remote: 'r2'),
        pair('p2', 'succeeded', nominated: true, local: 'l2', remote: 'r2'),
      ]);
      expect(r.selected, 'host ↔ relay');
      expect(
        summarizeStats([...candidates, pair('p1', 'failed', nominated: true)])
            .selected,
        isNull,
      );
    });

    test('is tolerant of strings for booleans, unknown states and missing candidates', () {
      final r = summarizeStats([
        StatEntry('p1', 'candidate-pair', {
          'state': 'succeeded',
          'nominated': 'true',
          'localCandidateId': 'gone',
        }),
        StatEntry('p2', 'candidate-pair', {'state': 'mystery'}),
        const StatEntry('x', 'inbound-rtp', {'packetsLost': 3}),
      ]);
      expect((r.pairs.total, r.selected), (1, '? ↔ ?'));
      expect(summarizeStats(const []).pairs.total, 0);
    });
  });

  test('the summary reads like a status board', () {
    const d = CallDiagnostics(
      iceState: 'Checking',
      connectionState: 'Connecting',
      gathering: 'Complete',
      local: {'relay': 4, 'host': 5, 'srflx': 2},
      remote: {'host': 3},
      pairs: PairCounts(succeeded: 0, inProgress: 2, waiting: 1, failed: 9),
      relayOnly: true,
    );
    expect(d.summary, '''
ICE Checking · call Connecting · gathering Complete · RELAY ONLY
Mine: host 5 · srflx 2 · relay 4
Theirs: host 3
Checks: 12 (0 ok · 2 trying · 1 waiting · 9 failed)
Path: none yet''');
    expect(const CallDiagnostics().summary, contains('Mine: none'));
    expect(
      const CallDiagnostics(selectedPath: 'relay ↔ relay').summary,
      endsWith('Path: relay ↔ relay'),
    );
  });
}
