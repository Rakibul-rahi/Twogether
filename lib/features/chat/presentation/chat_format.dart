import 'package:intl/intl.dart';

/// "Today", "Yesterday", "Mon 8 Dec", or "8 Dec 2025": the day heading above the first message of a day.
String chatDayLabel(DateTime day, DateTime now) {
  final d = day.toLocal(), n = now.toLocal();
  final days = DateTime(
    n.year,
    n.month,
    n.day,
  ).difference(DateTime(d.year, d.month, d.day)).inDays;
  if (days == 0) return 'Today';
  if (days == 1) return 'Yesterday';
  if (d.year == n.year) return DateFormat('EEE d MMM').format(d);
  return DateFormat('d MMM y').format(d);
}

/// "9:41 AM" in the person's own clock.
String chatTime(DateTime at) => DateFormat.jm().format(at.toLocal());

/// Whether two moments fall on the same calendar day for this person.
bool sameChatDay(DateTime a, DateTime b) {
  final x = a.toLocal(), y = b.toLocal();
  return x.year == y.year && x.month == y.month && x.day == y.day;
}
