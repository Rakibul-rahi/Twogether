import 'package:intl/intl.dart';

import 'moment.dart';

/// Moments of one calendar day (on this phone), newest first.
class MomentDay {
  const MomentDay(this.day, this.moments);

  final DateTime day;
  final List<Moment> moments;
}

/// The calendar day a moment belongs to for the person reading: when it was shared, on their phone. A moment
/// that is still being saved has no time yet and counts as just now.
DateTime momentDay(Moment m, DateTime now) {
  final at = (m.createdAt ?? now).toLocal();
  return DateTime(at.year, at.month, at.day);
}

/// Splits a newest-first feed into days, keeping the order.
List<MomentDay> groupByDay(Iterable<Moment> moments, DateTime now) {
  final days = <MomentDay>[];
  for (final m in moments) {
    final day = momentDay(m, now);
    if (days.isNotEmpty && days.last.day == day) {
      days.last.moments.add(m);
    } else {
      days.add(MomentDay(day, [m]));
    }
  }
  return days;
}

/// "Today", "Yesterday", else "Sat 12 Dec" (with the year once it is not this year).
String dayLabel(DateTime day, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final gap = today.difference(day).inDays;
  if (gap == 0) return 'Today';
  if (gap == 1) return 'Yesterday';
  return DateFormat(day.year == now.year ? 'EEE d MMM' : 'EEE d MMM y')
      .format(day);
}
