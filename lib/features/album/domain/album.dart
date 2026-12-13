import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/firebase/timestamp_converter.dart';

part 'album.freezed.dart';
part 'album.g.dart';

@freezed
abstract class Album with _$Album {
  const factory Album({
    required String id,
    required String name,
    @Default('') String createdBy,
    @TimestampConverter() DateTime? createdAt,
  }) = _Album;

  factory Album.fromJson(Map<String, dynamic> json) => _$AlbumFromJson(json);
}

@freezed
abstract class AlbumPhoto with _$AlbumPhoto {
  const factory AlbumPhoto({
    required String id,
    required String authorId,
    required String mediaUrl,
    @Default('') String mediaPath,
    String? caption,
    @TimestampConverter() DateTime? createdAt,
  }) = _AlbumPhoto;

  factory AlbumPhoto.fromJson(Map<String, dynamic> json) => _$AlbumPhotoFromJson(json);
}
