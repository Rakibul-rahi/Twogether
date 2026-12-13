import 'dart:async';
import 'dart:io';

import 'package:couple/core/backend/backend_client.dart';
import 'package:couple/core/errors/friendly_error.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  FirebaseException fb(String code, [String message = 'raw plugin text']) =>
      FirebaseException(plugin: 'cloud_firestore', code: code, message: message);
  FirebaseAuthException auth(String code) => FirebaseAuthException(code: code, message: 'raw auth text');

  group('what people see', () {
    test('wrong sign-in details, however Firebase names them', () {
      for (final code in ['wrong-password', 'user-not-found', 'invalid-credential']) {
        expect(friendlyError(auth(code)), 'Email or password is incorrect.');
      }
    });

    test('common sign-up problems', () {
      expect(friendlyError(auth('email-already-in-use')), contains('already exists'));
      expect(friendlyError(auth('weak-password')), contains('stronger password'));
      expect(friendlyError(auth('invalid-email')), contains("doesn't look right"));
      expect(friendlyError(auth('too-many-requests')), contains('Too many attempts'));
    });

    test('being offline, from every layer', () {
      for (final e in [
        const SocketException('Failed host lookup'),
        TimeoutException('later'),
        http.ClientException('connection closed'),
        fb('unavailable'),
        fb('deadline-exceeded'),
        auth('network-request-failed'),
      ]) {
        expect(friendlyError(e), 'Check your internet connection and try again.', reason: '$e');
      }
    });

    test('Firestore refusals', () {
      expect(friendlyError(fb('permission-denied')), "You don't have permission to do that.");
      expect(friendlyError(fb('unauthenticated')), 'Please sign in again.');
      expect(friendlyError(fb('not-found')), contains("couldn't find that"));
      expect(friendlyError(fb('resource-exhausted')), contains('Too many requests'));
    });

    test('Worker errors by status, never by server text', () {
      expect(friendlyError(const BackendException('Not your couple', statusCode: 403)), "You don't have permission to do that.");
      expect(friendlyError(const BackendException('Invalid token', statusCode: 401)), 'Please sign in again.');
      expect(friendlyError(const BackendException('Internal error', statusCode: 500)), contains('server had a problem'));
      expect(friendlyError(const BackendException('Bad coupleId', statusCode: 400)), 'Something went wrong. Please try again.');
      expect(friendlyError(const BackendException('no status')), 'Something went wrong. Please try again.');
    });

    test('messages written for people pass through untouched, even with an action', () {
      const e = FriendlyException('That code has expired. Ask for a new one.');
      expect(friendlyError(e), 'That code has expired. Ask for a new one.');
      expect(friendlyError(e, action: 'connect'), 'That code has expired. Ask for a new one.');
    });

    test('anything unexpected becomes a generic message', () {
      expect(friendlyError(StateError('bad state: boom')), 'Something went wrong. Please try again.');
      expect(friendlyError(fb('some-new-code')), 'Something went wrong. Please try again.');
      expect(friendlyError(auth('some-new-code')), 'Something went wrong. Please try again.');
    });

    test('an action reads as a sentence', () {
      expect(friendlyError(fb('unavailable'), action: 'send your answer'),
          "Couldn't send your answer. Check your internet connection and try again.");
    });
  });

  test('no message ever leaks technical text', () {
    final errors = <Object>[
      auth('wrong-password'),
      auth('x'),
      fb('permission-denied', 'Missing or insufficient permissions.'),
      fb('x', 'PERMISSION_DENIED: projects/couple-a988a/databases'),
      const BackendException('Cloudinary signature mismatch', statusCode: 500),
      const SocketException('OS Error: Connection refused, errno = 111'),
      StateError('Null check operator used on a null value'),
      Exception('boom'),
    ];
    const banned = ['Exception', 'Error', 'firebase', 'cloud_firestore', 'PERMISSION', 'errno', 'projects/', 'Cloudinary', 'null', 'Null'];
    for (final e in errors) {
      final text = friendlyError(e, action: 'do it');
      for (final b in banned) {
        expect(text.contains(b), isFalse, reason: '"$text" contains "$b" (from $e)');
      }
    }
  });
}
