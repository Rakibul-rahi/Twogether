import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/backend/cloudinary_upload.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/timestamp_converter.dart';
import '../domain/chat_message.dart';

/// Chat messages and read state in Firestore, and photo upload through the Worker. Kept thin on purpose: the
/// decisions (paging, send states, unread, retry) live in the providers, which the tests run against a fake of
/// this class.
class ChatRepository {
  ChatRepository(this._db, this._backend);

  final FirebaseFirestore _db;
  final BackendClient _backend;

  CollectionReference<Map<String, dynamic>> _messages(String coupleId) =>
      _db.collection(FirestorePaths.messages(coupleId));

  ChatMessage? _parse(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    try {
      return ChatMessage.fromJson(d.dataWithId())
          .copyWith(pending: d.metadata.hasPendingWrites);
    } catch (e) {
      debugPrint(
        'Skipping unreadable message ${d.id}: $e',
      ); // one bad document must not break the chat
      return null;
    }
  }

  /// A fresh message id (also the photo's file name, so the same id is reused when a photo is retried).
  String newMessageId(String coupleId) => _messages(coupleId).doc().id;

  /// The newest [chatPageSize] messages, newest first, live. Includes my own sends still waiting for the
  /// server (`pending`). An unsent message just drops out and the page refills from older ones.
  Stream<List<ChatMessage>> watchLatest(String coupleId) =>
      _messages(coupleId)
          .orderBy('createdAt', descending: true)
          .limit(chatPageSize)
          .snapshots(includeMetadataChanges: true)
          .map((s) => [for (final d in s.docs) ?_parse(d)]);

  /// The next [chatPageSize] messages older than [before] (a one-time read), newest first.
  Future<List<ChatMessage>> fetchOlder(
    String coupleId, {
    required DateTime before,
  }) async {
    final snap = await _messages(coupleId)
        .orderBy('createdAt', descending: true)
        .startAfter([Timestamp.fromDate(before)])
        .limit(chatPageSize)
        .get();
    return [for (final d in snap.docs) ?_parse(d)];
  }

  Stream<ChatState> watchState(String coupleId, String uid) => _db
      .doc(FirestorePaths.chatState(coupleId, uid))
      .snapshots()
      .map(
        (s) => s.exists
            ? ChatState.fromJson(s.data() ?? const {})
            : const ChatState(),
      );

  /// Sends a text message. Completes when the server has it; offline it waits (the message already shows as
  /// sending). The partner's push is best effort and only after the server has it.
  Future<void> sendText({
    required String coupleId,
    required String uid,
    required String id,
    required String text,
  }) async {
    await _messages(coupleId).doc(id).set({
      'authorId': uid,
      'kind': 'text',
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
    _backend.notify(coupleId, 'message', id);
  }

  /// Uploads [file] through the Worker's signature, then sends the photo message. Retrying with the same [id]
  /// is safe: the signed upload never overwrites, so a file that already went up is reused.
  Future<void> sendPhoto({
    required String coupleId,
    required String uid,
    required String id,
    required File file,
    required int width,
    required int height,
  }) async {
    final signed = await _backend.post('/media/sign', {
      'coupleId': coupleId,
      'messageId': id,
    });
    final url = await uploadSigned(signed, file);
    await _messages(coupleId).doc(id).set({
      'authorId': uid,
      'kind': 'photo',
      'mediaPath': FirestorePaths.chatMedia(coupleId, uid, id),
      'mediaUrl': url,
      'width': width,
      'height': height,
      'createdAt': FieldValue.serverTimestamp(),
    });
    _backend.notify(coupleId, 'message', id);
  }

  /// Unsends my message: it disappears for both of us at once. A photo's file is removed afterwards, best
  /// effort (a leftover file is harmless and is cleaned up when the couple's data is purged).
  Future<void> unsend({
    required String coupleId,
    required ChatMessage message,
  }) async {
    await _messages(coupleId).doc(message.id).delete();
    if (message.kind == ChatMessageKind.photo) {
      await removeUploadedPhoto(coupleId, message.id);
    }
  }

  /// Removes the uploaded file for [id], if any (for a photo that was discarded before it was sent).
  Future<void> removeUploadedPhoto(String coupleId, String id) async {
    try {
      await _backend.post('/media/delete', {
        'coupleId': coupleId,
        'messageId': id,
      });
    } catch (e) {
      debugPrint('Could not remove chat photo $id: $e');
    }
  }

  /// "I have read everything up to now" (server time). The partner sees it as Seen.
  Future<void> markRead({required String coupleId, required String uid}) =>
      _db.doc(FirestorePaths.chatState(coupleId, uid)).set({
        'lastReadAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

  Future<void> setMuted({
    required String coupleId,
    required String uid,
    required bool muted,
  }) => _db.doc(FirestorePaths.chatState(coupleId, uid)).set({
    'muted': muted,
  }, SetOptions(merge: true));
}
