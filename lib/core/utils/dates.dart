import 'package:intl/intl.dart';

final _dayKey = DateFormat('yyyy-MM-dd');

/// Local calendar day, e.g. 2026-12-08. Moments are grouped by the *author's* local day.
String localDateKey([DateTime? at]) => _dayKey.format(at ?? DateTime.now());

/// UTC calendar day used for the shared daily question.
/// TODO: switch to a per-couple "question timezone" so the question changes at a sensible hour for both.
String utcDateKey([DateTime? at]) => _dayKey.format((at ?? DateTime.now()).toUtc());

int minutesSinceMidnight(DateTime t) => t.hour * 60 + t.minute;

/// Partner's wall-clock time, from the UTC offset they report on each app open.
DateTime partnerLocalTime(int utcOffsetMinutes, [DateTime? now]) =>
    (now ?? DateTime.now()).toUtc().add(Duration(minutes: utcOffsetMinutes));

/// Whether [minutes] (since midnight) falls inside a sleep window that may wrap past midnight.
bool isWithinWindow(int minutes, int start, int end) =>
    start <= end ? minutes >= start && minutes < end : minutes >= start || minutes < end;

String formatMinutes(int minutes) {
  final h = minutes ~/ 60, m = minutes % 60;
  return DateFormat.jm().format(DateTime(2000, 1, 1, h, m));
}
