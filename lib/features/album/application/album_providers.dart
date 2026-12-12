import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../data/album_repository.dart';
import '../domain/album.dart';

final albumRepositoryProvider = Provider<AlbumRepository>(
  (ref) => AlbumRepository(ref.watch(firestoreProvider), ref.watch(backendProvider)),
);

final albumsProvider = StreamProvider<List<Album>>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  if (coupleId == null) return Stream.value(const []);
  return ref.watch(albumRepositoryProvider).watchAlbums(coupleId);
});

final albumPhotosProvider = StreamProvider.family<List<AlbumPhoto>, String>((ref, albumId) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  if (coupleId == null) return Stream.value(const []);
  return ref.watch(albumRepositoryProvider).watchPhotos(coupleId, albumId);
});

/// Only the newest photo of an album: its cover on the albums list.
final albumCoverProvider = StreamProvider.family<AlbumPhoto?, String>((ref, albumId) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  if (coupleId == null) return Stream.value(null);
  return ref.watch(albumRepositoryProvider).watchPhotos(coupleId, albumId, limit: 1).map((p) => p.firstOrNull);
});
