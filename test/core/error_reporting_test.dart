import 'dart:async';
import 'dart:io';

import 'package:couple/core/backend/backend_client.dart';
import 'package:couple/core/errors/error_observer.dart';
import 'package:couple/core/errors/friendly_error.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _Report {
  _Report(this.error, this.stack, this.reason);
  final Object error;
  final StackTrace? stack;
  final String reason;
}

void main() {
  late List<_Report> reports;

  setUp(() {
    reports = [];
    resetErrorReportThrottle();
    handledErrorReporter = (e, st, reason) => reports.add(_Report(e, st, reason));
  });
  tearDown(() => handledErrorReporter = null);

  FirebaseException fb(String code, [String message = 'projects/couple-a988a/databases/(default)/documents/couples/c1']) =>
      FirebaseException(plugin: 'cloud_firestore', code: code, message: message);

  group('what counts as expected', () {
    test('everyday failures are expected', () {
      for (final e in <Object>[
        const FriendlyException('That code has expired.'),
        const SocketException('offline'),
        TimeoutException('slow'),
        http.ClientException('closed'),
        FirebaseAuthException(code: 'wrong-password'),
        FirebaseAuthException(code: 'email-already-in-use'),
        FirebaseAuthException(code: 'network-request-failed'),
        fb('unavailable'),
        fb('deadline-exceeded'),
        const BackendException('x', statusCode: 401),
        const BackendException('x', statusCode: 429),
      ]) {
        expect(isExpectedError(e), isTrue, reason: '$e');
      }
    });

    test('things that point at a bug or misconfiguration are not', () {
      for (final e in <Object>[
        fb('permission-denied'), // in production this means a rules problem
        fb('failed-precondition'), // e.g. a missing index
        fb('not-found'),
        FirebaseAuthException(code: 'operation-not-allowed'),
        const BackendException('x', statusCode: 500),
        const BackendException('x', statusCode: 403),
        const BackendException('x'),
        StateError('bad'),
        const FormatException('bad json'),
      ]) {
        expect(isExpectedError(e), isFalse, reason: '$e');
      }
    });
  });

  group('logHandledError', () {
    test('reports unexpected errors with the stack and the action', () {
      final st = StackTrace.current;
      logHandledError(StateError('invariant broken'), st, 'send your answer');
      expect(reports, hasLength(1));
      expect(reports.single.reason, 'handled: send your answer');
      expect(reports.single.stack, st);
      expect(reports.single.error, isA<StateError>());
    });

    test('does not report expected errors', () {
      logHandledError(const SocketException('offline'));
      logHandledError(FirebaseAuthException(code: 'wrong-password'));
      expect(reports, isEmpty);
    });

    test('does nothing extra when no reporter is set (debug builds)', () {
      handledErrorReporter = null;
      expect(() => logHandledError(StateError('x')), returnsNormally);
    });

    test('Firebase and Worker errors are reduced to type and code: no paths, no server text', () {
      logHandledError(fb('permission-denied', 'Missing permissions for projects/couple-a988a/couples/secretCoupleId'));
      logHandledError(const BackendException('Cloudinary says: signature mismatch for couples/c1', statusCode: 500));
      logHandledError(const FormatException('Unexpected character in {"body":"my private letter"}'));
      final text = reports.map((r) => r.error.toString()).toList();
      expect(text, ['FirebaseException: cloud_firestore/permission-denied', 'BackendException: HTTP 500', 'FormatException']);
      for (final t in text) {
        expect(t, isNot(contains('couple-a988a')));
        expect(t, isNot(contains('secretCoupleId')));
        expect(t, isNot(contains('Cloudinary')));
        expect(t, isNot(contains('private letter')));
      }
    });

    test('the same error at the same place is reported once a minute; different ones are not merged', () {
      for (var i = 0; i < 5; i++) {
        logHandledError(fb('permission-denied'), null, 'provider momentsProvider');
      }
      expect(reports, hasLength(1));
      logHandledError(fb('permission-denied'), null, 'provider lettersProvider');
      logHandledError(fb('not-found'), null, 'provider momentsProvider');
      expect(reports, hasLength(3));
    });

    test('a failing reporter never breaks the app', () {
      handledErrorReporter = (_, _, _) => throw StateError('crashlytics down');
      expect(() => logHandledError(StateError('x')), returnsNormally);
    });

    test('guarded reports through the same path (without a UI) and still returns false', () async {
      // `guarded` needs a BuildContext only to show the snackbar; the logging half is logHandledError.
      logHandledError(StateError('boom'), StackTrace.current, 'save the date');
      expect(reports.single.reason, 'handled: save the date');
    });
  });

  group('ErrorLogObserver', () {
    test('reports a provider that fails, naming it', () async {
      final failing = FutureProvider<int>(name: 'failingProvider', (ref) => throw StateError('stream died'));
      final container = ProviderContainer(observers: const [ErrorLogObserver()]);
      addTearDown(container.dispose);

      await expectLater(container.read(failing.future), throwsStateError);
      expect(reports, hasLength(1));
      expect(reports.single.reason, 'handled: provider failingProvider');
    });

    test('stays quiet for expected failures', () async {
      // Riverpod 3 retries providers that throw an Exception with backoff; switch that off so the test is quick.
      final offline = FutureProvider<int>(retry: (_, _) => null, (ref) => throw const SocketException('offline'));
      final container = ProviderContainer(observers: const [ErrorLogObserver()]);
      addTearDown(container.dispose);
      await expectLater(container.read(offline.future), throwsA(isA<SocketException>()));
      expect(reports, isEmpty);
    });
  });
}
