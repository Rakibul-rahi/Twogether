import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../errors/friendly_error.dart';
import '../firebase/firebase_providers.dart';

/// Address of the Cloudflare Worker in /worker (shown by `npx wrangler deploy`).
/// Can also be set at build time: --dart-define=WORKER_URL=https://...
const workerUrl = String.fromEnvironment(
  'WORKER_URL',
  defaultValue: 'https://couple-worker.YOUR-SUBDOMAIN.workers.dev',
);

/// A failed Worker call. [message] is for developers (logs); show people `friendlyError(e)`, which
/// goes by [statusCode].
class BackendException implements Exception {
  const BackendException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Talks to the app's only server, a free Cloudflare Worker, with the user's Firebase ID token.
/// It sends push notifications to the partner and signs media uploads to Cloudinary.
class BackendClient {
  BackendClient(this._auth, [http.Client? client]) : _http = client ?? http.Client();

  final FirebaseAuth _auth;
  final http.Client _http;

  Future<Map<String, dynamic>> post(String path, Map<String, Object?> body) async {
    final user = _auth.currentUser;
    if (user == null) throw const FriendlyException('Please sign in again.');
    final token = await user.getIdToken();
    final res = await _http
        .post(
          Uri.parse('$workerUrl$path'),
          headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 30));
    final json = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode != 200) throw BackendException(json['error'] as String? ?? 'Server error ${res.statusCode}', statusCode: res.statusCode);
    return json;
  }

  /// Pushes a notification to the partner about something the user just did.
  /// Best effort: a failed push never fails the action itself.
  void notify(String coupleId, String event, [String? id]) {
    unawaited(post('/notify', {'coupleId': coupleId, 'event': event, 'id': id}).then<void>(
      (_) {},
      onError: (Object e) => debugPrint('Push for $event failed: $e'),
    ));
  }
}

final backendProvider = Provider<BackendClient>((ref) => BackendClient(ref.watch(firebaseAuthProvider)));
