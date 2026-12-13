import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/backend/cloudinary_upload.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/timestamp_converter.dart';
import '../domain/album.dart';

const maxAlbumPhotoBytes = 10 * 1024 * 1024;

/// Shared albums live in Firestore; the photos on Cloudinary (the Worker signs each upload for one
/// fixed path inside the couple's folder). Either partner can add to and tidy the shared space.
class AlbumRepository {
  AlbumRepository(this._db, this._backend);

  final FirebaseFirestore _db;
  final BackendClient _backend;

  CollectionReference<Map<String, dynamic>> _albums(String coupleId) => _db.collection(FirestorePaths.albums(coupleId));
  CollectionReference<Map<String, dynamic>> _photos(String coupleId, String albumId) =>
      _db.collection(FirestorePaths.albumPhotos(coupleId, albumId));

  Stream<List<Album>> watchAlbums(String coupleId) => _albums(coupleId)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => [for (final d in s.docs) Album.fromJson(d.dataWithId())]);

  Stream<List<AlbumPhoto>> watchPhotos(String coupleId, String albumId, {int? limit}) {
    var q = _photos(coupleId, albumId).orderBy('createdAt', descending: true);
    if (limit != null) q = q.limit(limit);
    return q.snapshots().map((s) => [for (final d in s.docs) AlbumPhoto.fromJson(d.dataWithId())]);
  }

  Future<String> createAlbum(String coupleId, String uid, String name) async {
    final doc = _albums(coupleId).doc();
    await doc.set({'name': name.trim(), 'createdBy': uid, 'createdAt': FieldValue.serverTimestamp()});
    return doc.id;
  }

  Future<void> renameAlbum(String coupleId, String albumId, String name) =>
      _albums(coupleId).doc(albumId).update({'name': name.trim()});

  /// Removes the album, its photos and their media. Media removal is best effort: a failure there
  /// never blocks deleting the album itself.
  Future<void> deleteAlbum(String coupleId, String albumId) async {
    final photos = await _photos(coupleId, albumId).get();
    for (final p in photos.docs) {
      await _removeMedia(coupleId, albumId, p.id);
      await p.reference.delete();
    }
    await _albums(coupleId).doc(albumId).delete();
  }

  Future<AlbumPhoto> addPhoto({
    required String coupleId,
    required String albumId,
    required String authorId,
    required File file,
    String? caption,
  }) async {
    if (await file.length() > maxAlbumPhotoBytes) throw const FriendlyException('That photo is too large.');
    final doc = _photos(coupleId, albumId).doc();
    final signed = await _backend.post('/media/sign', {'coupleId': coupleId, 'albumId': albumId, 'photoId': doc.id});
    final url = await uploadSigned(signed, file);
    final cleanCaption = (caption?.trim().isEmpty ?? true) ? null : caption!.trim();
    final path = FirestorePaths.albumPhotoMedia(coupleId, albumId, doc.id);
    await doc.set({
      'authorId': authorId,
      'mediaPath': path,
      'mediaUrl': url,
      'caption': cleanCaption,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return AlbumPhoto(id: doc.id, authorId: authorId, mediaUrl: url, mediaPath: path, caption: cleanCaption);
  }

  Future<void> setCaption(String coupleId, String albumId, String photoId, String? caption) =>
      _photos(coupleId, albumId).doc(photoId).update({'caption': (caption?.trim().isEmpty ?? true) ? null : caption!.trim()});

  Future<void> deletePhoto(String coupleId, String albumId, String photoId) async {
    await _removeMedia(coupleId, albumId, photoId); // the Worker reads the photo document, so media goes first
    await _photos(coupleId, albumId).doc(photoId).delete();
  }

  Future<void> _removeMedia(String coupleId, String albumId, String photoId) async {
    try {
      await _backend.post('/media/delete', {'coupleId': coupleId, 'albumId': albumId, 'photoId': photoId});
    } catch (_) {
      // Orphaned media is cleaned up when the couple is purged; never block the user's delete.
    }
  }
}
