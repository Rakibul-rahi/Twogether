import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/analytics/analytics.dart';
import '../../../core/config/app_env.dart';
import '../../../core/notifications/love_alert.dart';
import '../../../core/notifications/moment_reminders.dart';
import '../../calls/application/call_debug.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/widgets/access_gate.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/adaptive.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../auth/application/auth_providers.dart';
import '../../couple/application/couple_providers.dart';
import '../../mood/application/mood_providers.dart';
import '../../mood/presentation/mood_picker.dart';
import '../../pairing/application/pending_invite.dart';
import '../../profile/application/profile_providers.dart';
import '../../profile/presentation/profile_photo.dart';
import '../../../core/widgets/screen_body.dart';
import 'app_lock_gate.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProfileProvider).value;
    final couple = ref.watch(currentCoupleProvider).value;
    final lock = ref.watch(appLockEnabledProvider).value ?? false;
    final uid = ref.watch(currentUidProvider);
    // Couple-only settings (anniversary, unpair) make no sense without a partner, so they are hidden.
    final paired = ref.watch(accessProvider) == Access.paired;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile & settings')),
      // The screen has the side padding already.
      body: ListTileTheme.merge(
        contentPadding: EdgeInsets.zero,
        child: ScreenBody(
          children: [
            const ProfilePhotoEditor(),
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text('Name'),
              subtitle: Text(me?.displayName ?? ''),
              onTap: () async {
                final name = await _prompt(
                  context,
                  'Your name',
                  me?.displayName ?? '',
                );
                if (name != null && name.trim().isNotEmpty && uid != null) {
                  if (!context.mounted) return;
                  await guarded(
                    context,
                    () => ref
                        .read(userRepositoryProvider)
                        .updateProfile(uid, displayName: name.trim()),
                    action: 'save your name',
                  );
                }
              },
            ),
            if (paired)
              ListTile(
                leading: const Icon(Icons.mood_rounded),
                title: const Text('Your mood'),
                subtitle: Text(
                  ref.watch(myMoodProvider)?.label ??
                      'Let your partner know how you feel',
                ),
                onTap: () => showMoodPicker(context, ref),
              ),
            ListTile(
              leading: const Icon(Icons.bedtime_outlined),
              title: const Text('Sleep schedule'),
              subtitle: Text(
                me?.sleepStartMinutes == null
                    ? 'Lets your partner know when you\'re asleep'
                    : '${formatMinutes(me!.sleepStartMinutes!)} – ${formatMinutes(me.sleepEndMinutes ?? 420)}',
              ),
              onTap: () async {
                final start = await showTimePicker(
                  context: context,
                  initialTime: const TimeOfDay(hour: 23, minute: 0),
                  helpText: 'Usually asleep at',
                );
                if (start == null || !context.mounted) return;
                final end = await showTimePicker(
                  context: context,
                  initialTime: const TimeOfDay(hour: 7, minute: 0),
                  helpText: 'Usually awake at',
                );
                if (end == null || uid == null) return;
                if (!context.mounted) return;
                await guarded(
                  context,
                  () => ref
                      .read(userRepositoryProvider)
                      .updateProfile(
                        uid,
                        sleepStart: start.hour * 60 + start.minute,
                        sleepEnd: end.hour * 60 + end.minute,
                      ),
                  action: 'save your sleep schedule',
                );
              },
            ),
            if (paired)
              ListTile(
                leading: const Icon(Icons.cake_outlined),
                title: const Text('Together since'),
                subtitle: Text(
                  couple?.relationshipStart == null
                      ? 'Set your anniversary'
                      : DateFormat.yMMMMd().format(couple!.relationshipStart!),
                ),
                onTap: () async {
                  if (couple == null) return;
                  final d = await showDatePicker(
                    context: context,
                    firstDate: DateTime(1970),
                    lastDate: DateTime.now(),
                    initialDate: couple.relationshipStart ?? DateTime.now(),
                  );
                  if (d == null || !context.mounted) return;
                  await guarded(
                    context,
                    () => ref
                        .read(coupleRepositoryProvider)
                        .setRelationshipStart(couple.id, d),
                    action: 'save the date',
                  );
                },
              ),
            SwitchListTile(
              secondary: const Icon(Icons.lock_outline),
              title: const Text('App lock'),
              subtitle: const Text('Require Face ID / fingerprint to open'),
              value: lock,
              onChanged: (v) =>
                  ref.read(appLockEnabledProvider.notifier).setEnabled(v),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.notifications_active_outlined),
              title: const Text('Daily moment reminders'),
              subtitle: const Text(
                'A nudge at 12:30 and 19:30 to share a moment, skipped once you have',
              ),
              value: ref.watch(momentRemindersEnabledProvider).value ?? true,
              onChanged: (v) => ref
                  .read(momentRemindersEnabledProvider.notifier)
                  .setEnabled(v),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.vibration_rounded),
              title: const Text('Vibrate and play a sound for love'),
              subtitle: const Text(
                'When your partner sends love while the app is open',
              ),
              value: ref.watch(loveAlertEnabledProvider).value ?? true,
              onChanged: (v) =>
                  ref.read(loveAlertEnabledProvider.notifier).setEnabled(v),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.insights_outlined),
              title: const Text('Share anonymous usage data'),
              subtitle: const Text(
                'Which features get used. Never your messages, photos or names.',
              ),
              value: ref.watch(analyticsEnabledProvider).value ?? true,
              onChanged: (v) =>
                  ref.read(analyticsEnabledProvider.notifier).setEnabled(v),
            ),
            // Testing aid, dev builds only: see docs/VIDEO_CALLS_PLAN.md.
            if (!appEnv.isProd)
              SwitchListTile(
                secondary: const Icon(Icons.hub_outlined),
                title: const Text('Calls: relay only (testing)'),
                subtitle: const Text(
                  'Both phones on: the call must go through the relay server',
                ),
                value: ref.watch(callRelayOnlyProvider),
                onChanged: (v) =>
                    ref.read(callRelayOnlyProvider.notifier).set(v),
              ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Sign out'),
              onTap: () async {
                final auth = ref.read(authRepositoryProvider);
                Navigator.of(context).pop();
                await auth.signOut();
              },
            ),
            if (paired)
              ListTile(
                leading: Icon(
                  Icons.heart_broken_outlined,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: const Text('Unpair'),
                subtitle: const Text(
                  'Reconnect within 30 days to get everything back',
                ),
                onTap: () => _confirmUnpair(context, ref),
              ),
            ListTile(
              leading: Icon(
                Icons.delete_forever_outlined,
                color: Theme.of(context).colorScheme.error,
              ),
              title: const Text('Delete account'),
              subtitle: const Text(
                'Your account and everything in it, for good',
              ),
              onTap: () => context.push(Routes.deleteAccount),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmUnpair(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Unpair?'),
        content: const Text(
          'You will both lose access to your shared space right away.\n\n'
          'Your moments, letters and answers are kept for 30 days. If you and your partner connect again '
          'with a new code within those 30 days, everything comes back. After that it is permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Unpair'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final analytics = ref.read(
      analyticsProvider,
    ); // read before the await: this screen closes itself
    try {
      await ref.read(pairingRepositoryProvider).unpair();
      analytics.unpaired();
      if (context.mounted) Navigator.of(context).pop();
    } catch (e, st) {
      logHandledError(e, st);
      if (context.mounted) {
        showSnack(context, friendlyError(e, action: 'unpair'));
      }
    }
  }

  Future<String?> _prompt(BuildContext context, String title, String initial) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        // As in text_prompt.dart: room for the field above the keyboard on a phone on its side.
        insetPadding: isShortLandscape(context)
            ? const EdgeInsets.symmetric(horizontal: 40, vertical: 4)
            : null,
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 60, // matches firestore.rules
          buildCounter: (
            _, {
            required currentLength,
            required isFocused,
            maxLength,
          }) => null,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, c.text),
            child: const Text('Save'),
          ),
        ],
      ),
    ).whenComplete(c.dispose);
  }
}
