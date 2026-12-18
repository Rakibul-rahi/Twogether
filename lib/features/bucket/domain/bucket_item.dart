import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/firebase/timestamp_converter.dart';

part 'bucket_item.freezed.dart';
part 'bucket_item.g.dart';

/// What kind of thing it is. `unknown` is a category from a newer app version: shown under "All".
enum BucketCategory {
  places,
  food,
  experiences,
  dreams,
  unknown;

  /// The categories a person can pick, in the order they're shown.
  static const pickable = [places, food, experiences, dreams];

  String get label => switch (this) {
    places => 'Places',
    food => 'Food',
    experiences => 'Experiences',
    dreams => 'Dreams',
    unknown => 'Other',
  };

  /// The label sent to analytics (a fixed set).
  String get analyticsLabel => name;
}

/// One thing to do together (`couples/{cid}/bucketItems/{id}`).
@freezed
abstract class BucketItem with _$BucketItem {
  const factory BucketItem({
    required String id,
    required String title,
    @JsonKey(unknownEnumValue: BucketCategory.unknown)
    @Default(BucketCategory.places)
    BucketCategory category,
    String? note,
    @Default(false) bool done,

    /// When and by whom it was ticked off (only while [done]).
    @TimestampConverter() DateTime? doneAt,
    String? doneBy,

    /// Cloudinary URLs of album photos (at most [bucketMaxPhotos]).
    @Default(<String>[]) List<String> photoUrls,
    @Default('') String createdBy,
    @TimestampConverter() DateTime? createdAt,
  }) = _BucketItem;

  factory BucketItem.fromJson(Map<String, dynamic> json) =>
      _$BucketItemFromJson(json);
}

/// Most photos on one item (the rules enforce it too).
const bucketMaxPhotos = 4;
