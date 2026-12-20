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
      'weak-password' || 'password-does-not-meet-requirements' => 'Choose a longer, stronger password.',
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

/// Receives errors worth a developer's attention (set in `bootstrap` to Crashlytics non-fatals in release).
typedef ErrorReporter = void Function(Object error, StackTrace? stack, String reason);

ErrorReporter? handledErrorReporter;

/// A sanitized stand-in for an error, so reports carry what went wrong but not user content or server text.
class ReportedError implements Exception {
  const ReportedError(this.type, [this.detail]);

  final String type;
  final String? detail;

  @override
  String toString() => detail == null ? type : '$type: $detail';
}

/// Errors that are a normal part of using the app (offline, wrong password, taken email, expired
/// session) and not worth a developer's attention. Anything else is reported.
bool isExpectedError(Object error) {
  if (error is FriendlyException || error is SocketException || error is TimeoutException || error is http.ClientException) {
    return true;
  }
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'invalid-email' || 'user-disabled' || 'user-not-found' || 'wrong-password' || 'invalid-credential' ||
      'invalid-login-credentials' || 'email-already-in-use' || 'weak-password' || 'too-many-requests' ||
      'network-request-failed' || 'requires-recent-login' || 'user-token-expired' => true,
      _ => false,
    };
  }
  if (error is FirebaseException) {
    return switch (error.code) { 'unavailable' || 'deadline-exceeded' || 'network-error' || 'cancelled' => true, _ => false };
  }
  if (error is BackendException) return error.statusCode == 401 || error.statusCode == 429;
  return false;
}

/// What actually gets reported: type and code only for Firebase and Worker errors (their messages can
/// carry document paths or server text), nothing from decoding errors (they quote the data).
Object _reportable(Object error) {
  if (error is FirebaseAuthException) return ReportedError('FirebaseAuthException', error.code);
  if (error is FirebaseException) return ReportedError('FirebaseException', '${error.plugin}/${error.code}');
  if (error is BackendException) return ReportedError('BackendException', 'HTTP ${error.statusCode ?? '?'}');
  if (error is FormatException) return const ReportedError('FormatException');
  return error;
}

final _recentlyReported = <String, DateTime>{};
const _reportThrottle = Duration(minutes: 1);

@visibleForTesting
void resetErrorReportThrottle() => _recentlyReported.clear();

/// Records a handled error: always to the debug console, and, if it is unexpected, to the reporter
/// (sanitized, and at most once a minute per distinct error, so one failure that hits many screens at
/// once is a single report).
void logHandledError(Object error, [StackTrace? stack, String? action]) {
  debugPrint('Handled error: $error\n${stack ?? ''}');
  final reporter = handledErrorReporter;
  if (reporter == null || isExpectedError(error)) return;
  final report = _reportable(error);
  final reason = action == null ? 'handled' : 'handled: $action';
  final key = '$report|$reason';
  final now = DateTime.now();
  final last = _recentlyReported[key];
  if (last != null && now.difference(last) < _reportThrottle) return;
  if (_recentlyReported.length >= 50) _recentlyReported.clear();
  _recentlyReported[key] = now;
  try {
    reporter(report, stack, reason);
  } catch (_) {
    // Reporting must never break the app.
  }
}

/// Runs [task]. On failure it logs the error, shows a friendly snackbar ("Couldn't [action]. …")
/// and returns false, so a failed write never ends as an unhandled exception.
Future<bool> guarded(BuildContext context, Future<void> Function() task, {required String action}) async {
  try {
    await task();
    return true;
  } catch (e, st) {
    logHandledError(e, st, action);
    if (context.mounted) showSnack(context, friendlyError(e, action: action));
    return false;
  }
}
