import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../backend/backend_client.dart';
import '../widgets/async_value_view.dart';

/// An error whose message was written for the user ("That code has expired."). [friendlyError]
/// shows it as is. Everything else is translated, never shown raw.
class FriendlyException implements Exception {
  const FriendlyException(this.message);

  final String message;

  @override
  String toString() => message;
}

const _generic = 'Something went wrong. Please try again.';
const _offline = 'Check your internet connection and try again.';
const _server = 'Our server had a problem. Please try again in a moment.';
const _denied = "You don't have permission to do that.";
const _tooMany = 'Too many requests. Please wait a moment and try again.';
const _signInAgain = 'Please sign in again.';

/// A short, plain-English message for [error], safe to show to a person. Never includes exception
/// class names, plugin names, status codes or server text. With [action] ("send your answer") the
/// result reads "Couldn't send your answer." followed by the reason.
String friendlyError(Object error, {String? action}) {
  if (error is FriendlyException) return error.message;
  final reason = _reason(error);
  return action == null ? reason : "Couldn't $action. $reason";
}

String _reason(Object error) {
  if (error is FirebaseAuthException) return _auth(error.code);
  if (error is FirebaseException) return _firebase(error.code);
  if (error is BackendException) return _backend(error.statusCode);
  if (error is SocketException || error is TimeoutException || error is http.ClientException) return _offline;
  return _generic;
}

String _auth(String code) => switch (code) {
      'invalid-email' => "That email address doesn't look right.",
      'user-disabled' => 'This account has been disabled.',
      'user-not-found' || 'wrong-password' || 'invalid-credential' || 'invalid-login-credentials' =>
        'Email or password is incorrect.',
      'email-already-in-use' => 'An account with that email already exists. Try signing in instead.',
      'weak-password' => 'Choose a stronger password (at least 6 characters).',
      'too-many-requests' => 'Too many attempts. Please wait a moment and try again.',
      'network-request-failed' => _offline,
      'operation-not-allowed' => "Email sign-in isn't available right now.",
      'requires-recent-login' || 'user-token-expired' => _signInAgain,
      _ => _generic,
    };

String _firebase(String code) => switch (code) {
      'permission-denied' => _denied,
      'unauthenticated' => _signInAgain,
      'not-found' => "We couldn't find that. It may have been removed.",
      'already-exists' => 'That already exists.',
      'resource-exhausted' => _tooMany,
      'unavailable' || 'deadline-exceeded' || 'network-error' => _offline,
      'failed-precondition' || 'aborted' => "That didn't go through. Please try again.",
      _ => _generic,
    };

String _backend(int? status) => switch (status) {
      401 => _signInAgain,
      403 => _denied,
      404 => "We couldn't find that. It may have been removed.",
      429 => _tooMany,
      final s? when s >= 500 => _server,
      _ => _generic,
    };

/// Where handled errors are recorded for developers. Debug console for now.
// TODO: send unexpected errors to Crashlytics as non-fatals (roadmap M0).
void logHandledError(Object error, [StackTrace? stack]) => debugPrint('Handled error: $error\n${stack ?? ''}');

/// Runs [task]. On failure it logs the error, shows a friendly snackbar ("Couldn't [action]. …")
/// and returns false, so a failed write never ends as an unhandled exception.
Future<bool> guarded(BuildContext context, Future<void> Function() task, {required String action}) async {
  try {
    await task();
    return true;
  } catch (e, st) {
    logHandledError(e, st);
    if (context.mounted) showSnack(context, friendlyError(e, action: action));
    return false;
  }
}
