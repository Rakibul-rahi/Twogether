import 'package:intl/intl.dart';

/// "Just now", "Today", "Yesterday" or "12 Dec": when a quiz was sent. Empty until the server has stamped it.
String quizWhen(DateTime? at, DateTime now) {
  if (at == null) return 'Just now';
  final a = at.toLocal(), n = now.toLocal();
  final days = DateTime(
    n.year,
    n.month,
    n.day,
  ).difference(DateTime(a.year, a.month, a.day)).inDays;
  if (days <= 0) return n.difference(a).inMinutes < 2 ? 'Just now' : 'Today';
  if (days == 1) return 'Yesterday';
  return DateFormat('d MMM').format(a);
}

/// "Open until 15 Dec" for an invite that expires at [end].
String quizOpenUntil(DateTime end) =>
    'Open until ${DateFormat('d MMM').format(end.toLocal())}';
