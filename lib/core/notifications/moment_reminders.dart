import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../app/router.dart';
import '../../features/couple/application/couple_providers.dart';
import '../../features/profile/application/profile_providers.dart';
import '../utils/dates.dart';

/// Two gentle reminders a day to share a moment with the partner, scheduled on the phone itself (no Firestore
/// reads, no Worker): around lunch and in the evening, in the phone's own local time. Today's are skipped once a
/// moment was shared from this phone today. They are planned a week ahead as single notifications at exact
/// instants (so daylight-saving changes need no time-zone database) and planned again every time the app opens;
/// someone who doesn't open the app for a week stops getting them.

enum ReminderSlot { midday, evening }

/// When each reminder goes off, local time.
const reminderHour = {
  ReminderSlot.midday: (12, 30),
  ReminderSlot.evening: (19, 30),
};

/// How many days ahead are planned.
const reminderDays = 7;

/// Notification ids used by the reminders (two per day); nothing else uses this range.
const _firstId = 9100;
final reminderIds = [for (var i = 0; i < reminderDays * 2; i++) _firstId + i];

typedef PlannedReminder = ({int id, DateTime at, ReminderSlot slot});

/// The reminders to schedule from [now]: the next [reminderDays] days, both slots, skipping times already past
/// and, when [sharedToday], the rest of today.
List<PlannedReminder> planReminders(DateTime now, {required bool sharedToday}) {
  final out = <PlannedReminder>[];
  for (var day = 0; day < reminderDays; day++) {
    if (day == 0 && sharedToday) continue;
    for (final slot in ReminderSlot.values) {
      final (h, m) = reminderHour[slot]!;
      // Local DateTime: the phone's own zone, daylight saving included.
      final at = DateTime(now.year, now.month, now.day + day, h, m);
      if (!at.isAfter(now)) continue;
      out.add((id: _firstId + day * 2 + slot.index, at: at, slot: slot));
    }
  }
  return out;
}

/// The words of a reminder. [partner] is the partner's first name, or empty if it isn't known.
({String title, String body}) reminderText(ReminderSlot slot, String partner) {
  final who = partner.trim().isEmpty ? 'your partner' : partner.trim();
  return switch (slot) {
    ReminderSlot.midday => (
      title: 'A moment from your day? 📸',
      body: 'Show $who what your day looks like.',
    ),
    ReminderSlot.evening => (
      title: 'How was your day?',
      body: 'Tell $who with a moment 💛',
    ),
  };
}

/// Where the reminders actually go (a seam so tests can record them).
abstract class ReminderBackend {
  Future<void> init(void Function() onTap);
  Future<void> schedule(PlannedReminder r, String title, String body);
  Future<void> cancel(int id);
}

const _payload = 'moment_reminder';

class LocalReminderBackend implements ReminderBackend {
  LocalReminderBackend([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'reminders',
      'Daily reminders',
      channelDescription: 'A nudge at lunch and in the evening to share a moment with your partner',
      icon: 'ic_notification',
    ),
    iOS: DarwinNotificationDetails(),
  );

  @override
  Future<void> init(void Function() onTap) async {
    if (_ready) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        // Permission is asked once during onboarding (push setup); never here.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        if (r.payload == _payload) onTap();
      },
    );
    _ready = true;
    // Opened from a reminder while the app was closed.
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if ((launch?.didNotificationLaunchApp ?? false) &&
        launch?.notificationResponse?.payload == _payload) {
      onTap();
    }
  }

  @override
  Future<void> schedule(
    PlannedReminder r,
    String title,
    String body,
  ) => _plugin.zonedSchedule(
    id: r.id,
    title: title,
    body: body,
    // An exact instant, so UTC is fine: the local time was already resolved when it was planned.
    scheduledDate: tz.TZDateTime.from(r.at, tz.UTC),
    notificationDetails: _details,
    // A reminder doesn't need to be on the minute: no exact-alarm permission.
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    payload: _payload,
  );

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);
}

final reminderBackendProvider = Provider<ReminderBackend>(
  (ref) => LocalReminderBackend(),
);

/// The current time (a seam for tests).
final reminderClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

const momentRemindersPrefKey = 'moment_reminders_enabled';
const _sharedDayKey = 'moment_shared_day';

/// The "Daily moment reminders" setting (on by default).
class MomentRemindersEnabled extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async =>
      (await SharedPreferences.getInstance()).getBool(momentRemindersPrefKey) ??
      true;

  Future<void> setEnabled(bool value) async {
    await (await SharedPreferences.getInstance()).setBool(
      momentRemindersPrefKey,
      value,
    );
    state = AsyncData(value);
  }
}

final momentRemindersEnabledProvider =
    AsyncNotifierProvider<MomentRemindersEnabled, bool>(
      MomentRemindersEnabled.new,
    );

/// Call after a moment was shared: today's remaining reminders are dropped.
Future<void> noteMomentShared(WidgetRef ref) async {
  try {
    final now = ref.read(reminderClockProvider)();
    await (await SharedPreferences.getInstance()).setString(
      _sharedDayKey,
      localDateKey(now),
    );
  } catch (_) {
    return;
  }
  ref.invalidate(momentReminderSyncProvider);
}

Future<void> _queue = Future.value();

/// Keeps the scheduled reminders in step with the setting, the pairing and the partner's name, and plans them
/// again whenever the app comes back. Signed out, unpaired or switched off: none are left scheduled.
final momentReminderSyncProvider = Provider<void>((ref) {
  final uid = ref.watch(currentUidProvider);
  final couple = ref.watch(currentCoupleIdProvider);
  final enabled = ref.watch(momentRemindersEnabledProvider).value;
  final partner =
      ref.watch(partnerProfileProvider.select((p) => p.value?.firstName)) ?? '';
  final backend = ref.read(reminderBackendProvider);
  final now = ref.read(reminderClockProvider);
  if (enabled == null) return; // setting still loading

  // A newer run (the setting or pairing changed) replaces this one: runs go one at a time, and a replaced run
  // stops before scheduling anything, so a stale run can't leave reminders behind after "off".
  var replaced = false;
  ref.onDispose(() => replaced = true);

  Future<void> sync() async {
    await backend.init(() => ref.read(routerProvider).go(Routes.moments));
    for (final id in reminderIds) {
      await backend.cancel(id);
    }
    if (replaced || uid == null || couple == null || !enabled) return;
    final at = now();
    final prefs = await SharedPreferences.getInstance();
    final shared = prefs.getString(_sharedDayKey) == localDateKey(at);
    for (final r in planReminders(at, sharedToday: shared)) {
      if (replaced) return;
      final t = reminderText(r.slot, partner);
      await backend.schedule(r, t.title, t.body);
    }
  }

  _queue = _queue
      .then((_) => sync())
      .catchError((Object e) => debugPrint('Moment reminders: $e'));
  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(lifecycle.dispose);
});
