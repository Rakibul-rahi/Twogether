import 'package:couple/core/notifications/moment_reminders.dart';
import 'package:couple/features/couple/application/couple_providers.dart';
import 'package:couple/features/profile/application/profile_providers.dart';
import 'package:couple/features/profile/domain/app_user.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeBackend implements ReminderBackend {
  final scheduled = <({PlannedReminder r, String title, String body})>[];
  final cancelled = <int>[];

  /// Reminders scheduled and not cancelled since.
  final live = <int>{};

  @override
  Future<void> init(void Function() onTap) async {}

  @override
  Future<void> schedule(PlannedReminder r, String title, String body) async {
    scheduled.add((r: r, title: title, body: body));
    live.add(r.id);
  }

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    live.remove(id);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('planReminders', () {
    test('a full week at 12:30 and 19:30 when planned in the morning', () {
      final plan = planReminders(DateTime(2027, 3, 1, 9), sharedToday: false);
      expect(plan, hasLength(reminderDays * 2));
      expect(plan.first.at, DateTime(2027, 3, 1, 12, 30));
      expect(plan.first.slot, ReminderSlot.midday);
      expect(plan[1].at, DateTime(2027, 3, 1, 19, 30));
      expect(plan.last.at, DateTime(2027, 3, 7, 19, 30));
      expect(plan.map((r) => r.id).toSet(), hasLength(plan.length));
      expect(reminderIds, containsAll(plan.map((r) => r.id)));
    });

    test('times already past today are left out', () {
      final plan = planReminders(DateTime(2027, 3, 1, 15), sharedToday: false);
      expect(plan.first.at, DateTime(2027, 3, 1, 19, 30));
      expect(plan, hasLength(reminderDays * 2 - 1));
      expect(
        planReminders(
          DateTime(2027, 3, 1, 19, 30),
          sharedToday: false,
        ).first.at,
        DateTime(2027, 3, 2, 12, 30),
      );
    });

    test('nothing more today once a moment was shared', () {
      final plan = planReminders(DateTime(2027, 3, 1, 9), sharedToday: true);
      expect(plan.first.at, DateTime(2027, 3, 2, 12, 30));
      expect(plan, hasLength((reminderDays - 1) * 2));
    });

    test('crosses month ends', () {
      final plan = planReminders(DateTime(2027, 1, 30, 20), sharedToday: false);
      expect(plan.first.at, DateTime(2027, 1, 31, 12, 30));
      expect(plan.last.at, DateTime(2027, 2, 5, 19, 30));
    });
  });

  test('reminder words name the partner, or say "your partner"', () {
    expect(
      reminderText(ReminderSlot.midday, 'Sara').body,
      'Show Sara what your day looks like.',
    );
    expect(
      reminderText(ReminderSlot.evening, ' ').body,
      'Tell your partner with a moment 💛',
    );
    expect(
      reminderText(ReminderSlot.evening, 'Sara').title,
      'How was your day?',
    );
  });

  group('momentReminderSyncProvider', () {
    Future<_FakeBackend> run({
      String? couple = 'c1',
      bool enabled = true,
      String? sharedDay,
    }) async {
      SharedPreferences.setMockInitialValues({
        momentRemindersPrefKey: enabled,
        'moment_shared_day': ?sharedDay,
      });
      final backend = _FakeBackend();
      final container = ProviderContainer(
        overrides: [
          reminderBackendProvider.overrideWithValue(backend),
          reminderClockProvider.overrideWithValue(
            () => DateTime(2027, 3, 1, 9),
          ),
          currentUidProvider.overrideWithValue('me'),
          currentCoupleIdProvider.overrideWithValue(couple),
          partnerProfileProvider.overrideWith(
            (ref) => Stream.value(
              const AppUser(id: 'you', displayName: 'Sara Khan'),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.listen(momentReminderSyncProvider, (_, _) {});
      await container.read(momentRemindersEnabledProvider.future);
      await container.read(partnerProfileProvider.future);
      // Let the (async) sync for the final state finish.
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      return backend;
    }

    test('paired and on: a week of reminders naming the partner', () async {
      final b = await run();
      expect(b.cancelled, containsAll(reminderIds));
      expect(
        b.scheduled.map((s) => s.r.id).toSet(),
        hasLength(reminderDays * 2),
      );
      expect(b.scheduled.any((s) => s.body.contains('Sara')), isTrue);
    });

    test('switched off: everything cancelled, nothing scheduled', () async {
      final b = await run(enabled: false);
      expect(b.cancelled, containsAll(reminderIds));
      expect(b.scheduled, isEmpty);
    });

    test('not paired: nothing scheduled', () async {
      final b = await run(couple: null);
      expect(b.scheduled, isEmpty);
    });

    test(
      'switched off right after starting: nothing is left scheduled',
      () async {
        SharedPreferences.setMockInitialValues({momentRemindersPrefKey: true});
        final backend = _FakeBackend();
        final container = ProviderContainer(
          overrides: [
            reminderBackendProvider.overrideWithValue(backend),
            reminderClockProvider.overrideWithValue(
              () => DateTime(2027, 3, 1, 9),
            ),
            currentUidProvider.overrideWithValue('me'),
            currentCoupleIdProvider.overrideWithValue('c1'),
            partnerProfileProvider.overrideWith((ref) => Stream.value(null)),
          ],
        );
        addTearDown(container.dispose);
        container.listen(momentReminderSyncProvider, (_, _) {});
        await container.read(momentRemindersEnabledProvider.future);
        await Future<void>.delayed(Duration.zero);
        await container
            .read(momentRemindersEnabledProvider.notifier)
            .setEnabled(false);
        for (var i = 0; i < 40; i++) {
          await Future<void>.delayed(Duration.zero);
        }
        expect(backend.live, isEmpty);
      },
    );

    test('shared a moment today: starts tomorrow', () async {
      final b = await run(sharedDay: '2027-03-01');
      final days = b.scheduled.map((s) => s.r.at.day).toSet();
      expect(days, isNot(contains(1)));
      expect(days, contains(2));
    });
  });
}
