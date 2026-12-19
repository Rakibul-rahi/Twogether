import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;

import '../../../core/backend/backend_client.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/timestamp_converter.dart';
import '../../../core/utils/dates.dart';
import '../domain/moment.dart';

/// Cloudinary's free plan refuses larger uploads; videos above this are rejected up front.
const maxVideoBytes = 40 * 1024 * 1024;
const maxPhotoBytes = 10 * 1024 * 1024;

/// Moments live in Firestore; their photo/video lives on Cloudinary (free plan).
/// The Worker signs each upload for one fixed path inside the couple's folder.
class MomentsRepository {
  MomentsRepository(this._db, this._backend);

  final FirebaseFirestore _db;
  final BackendClient _backend;

  CollectionReference<Map<String, dynamic>> _col(String coupleId) =>
      _db.collection(FirestorePaths.moments(coupleId));

  /// The newest [limit] moments from both partners, newest first.
  Stream<List<Moment>> watchRecent(String coupleId, int limit) => _col(coupleId)
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .snapshots()
      .map((s) => s.docs.map((d) => Moment.fromJson(d.dataWithId())).toList());

  Stream<Moment?> watchLatestBy(String coupleId, String authorId) =>
      _col(coupleId)
          .where('authorId', isEqualTo: authorId)
          .orderBy('createdAt', descending: true)
          .limit(1)
          .snapshots()
          .map(
            (s) => s.docs.isEmpty
                ? null
                : Moment.fromJson(s.docs.first.dataWithId()),
          );

  Future<void> create({
    required String coupleId,
    required String authorId,
    required File file,
    required MomentType type,
    String? caption,
  }) async {
    final size = await file.length();
    if (size > (type == MomentType.video ? maxVideoBytes : maxPhotoBytes)) {
      throw FriendlyException(
        type == MomentType.video
            ? 'That video is too large. Try a shorter clip.'
            : 'That photo is too large.',
      );
    }

    final doc = _col(coupleId).doc();
    final signed = await _backend.post('/media/sign', {
      'coupleId': coupleId,
      'momentId': doc.id,
      'type': type.name,
    });
    final upload =
        http.MultipartRequest('POST', Uri.parse(signed['uploadUrl'] as String))
          ..fields.addAll(Map<String, String>.from(signed['fields'] as Map))
          ..files.add(await http.MultipartFile.fromPath('file', file.path));
    final res = await http.Response.fromStream(await upload.send());
    if (res.statusCode != 200) {
      // Only server-side failures say "server problem"; a 4xx from Cloudinary is not the user's connection or login.
      throw BackendException(
        'Upload failed (${res.statusCode})',
        statusCode: res.statusCode >= 500 ? res.statusCode : null,
      );
    }
    final mediaUrl =
        (jsonDecode(res.body) as Map<String, dynamic>)['secure_url'] as String;

    final now = DateTime.now();
    await doc.set({
      'authorId': authorId,
      'type': type.name,
      'storagePath': FirestorePaths.momentMedia(coupleId, doc.id),
      'mediaUrl': mediaUrl,
      'caption': (caption?.trim().isEmpty ?? true) ? null : caption!.trim(),
      'localDateKey': localDateKey(now),
      'localMinutes': minutesSinceMidnight(now),
      'reactions': <String, String>{},
      'createdAt': FieldValue.serverTimestamp(),
    });
    _backend.notify(coupleId, 'moment', doc.id);
  }

  /// Pass null to remove your reaction.
  Future<void> react(
    String coupleId,
    String momentId,
    String uid,
    String? emoji,
  ) =>
      _col(coupleId)
          .doc(momentId)
          .update({'reactions.$uid': emoji ?? FieldValue.delete()});

  Future<void> delete(String coupleId, Moment moment) async {
    // Media first: the Worker checks the moment document to confirm you're its author.
    await _backend
        .post('/media/delete', {'coupleId': coupleId, 'momentId': moment.id})
        .catchError((_) => <String, dynamic>{});
    await _col(coupleId).doc(moment.id).delete();
  }
}
