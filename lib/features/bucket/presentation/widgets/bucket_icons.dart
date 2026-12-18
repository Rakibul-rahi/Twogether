import 'package:material_ui/material_ui.dart';

import '../../domain/bucket_item.dart';

IconData bucketIcon(BucketCategory c) => switch (c) {
  BucketCategory.places => Icons.place_rounded,
  BucketCategory.food => Icons.restaurant_rounded,
  BucketCategory.experiences => Icons.celebration_rounded,
  BucketCategory.dreams => Icons.auto_awesome_rounded,
  BucketCategory.unknown => Icons.star_outline_rounded,
};
