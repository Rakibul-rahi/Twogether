import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase/firebase_providers.dart';

/// Product analytics, privacy first.
///
/// * Only the typed methods below can send anything: a fixed set of event names, and parameters that
///   are labels or 0/1 flags from a fixed set. No names, captions, letters, answers, codes, ids or
///   emails ever go through here, and no user id is set.
/// * Off in debug builds, and off when the person turns "Share anonymous usage data" off in Settings.
///   Collection is also disabled in the platform manifests, so it only starts after the saved choice
///   has been applied at launch (see [applyStoredAnalyticsPreference]).
/// * The event list is documented in docs/ANALYTICS.md.
class AppAnalytics {
  AppAnalytics(this._sink);

  final Future<void> Function(String name, Map<String, Object>? parameters) _sink;

  void _log(String name, [Map<String, Object>? parameters]) {
    // Fire and forget: analytics must never slow down or break what the person is doing.
    unawaited(_sink(name, parameters).catchError((Object e) => debugPrint('Analytics $name failed: $e')));
  }

  static int _flag(bool value) => value ? 1 : 0;
  static String _gameKind(String kind) => _oneOf(kind, {'wyr', 'likely', 'sentence', 'trivia', 'draw', 'date'});
  static String _dateTheme(String theme) =>
      _oneOf(theme, {'cozy_v1', 'world_v1', 'throwback_v1', 'dreams_v1'});
  static String _oneOf(String value, Set<String> allowed) => allowed.contains(value) ? value : 'other';

  // Account
  void signUp() => _log('sign_up', {'method': 'email'});
  void logIn() => _log('login', {'method': 'email'});
  void accountDeleted() => _log('account_deleted');

  /// A tab or screen came into view. [name] is one of our own fixed screen names.
  void screen(String name) => _log('screen_view', {'firebase_screen': name, 'firebase_screen_class': 'Flutter'});

  // Pairing funnel: sign_up → pair_code_created / pairing_completed
  void pairCodeCreated({required bool hasMessage}) => _log('pair_code_created', {'has_message': _flag(hasMessage)});
  void pairingCompleted({required bool hadMessage}) => _log('pairing_completed', {'had_message': _flag(hadMessage)});
  void unpaired() => _log('unpaired');

  // Engagement
  void momentShared({required String type, required bool hasCaption}) =>
      _log('moment_shared', {'type': _oneOf(type, {'photo', 'video'}), 'has_caption': _flag(hasCaption)});
  void tapSent() => _log('tap_sent');
  void profilePhotoSet() => _log('profile_photo_set');
  void moodSet() => _log('mood_set');
  void albumCreated() => _log('album_created');
  void albumPhotoAdded() => _log('album_photo_added');
  void milestoneAdded() => _log('milestone_added');
  void doodleSent() => _log('doodle_sent');
  void widgetPhotoPinned() => _log('widget_photo_pinned');
  void answerSubmitted() => _log('answer_submitted');
  void quizInvited() => _log('quiz_invited');
  void quizAnswered() => _log('quiz_answered');
  void quizReminded() => _log('quiz_reminded');
  void gameStarted({required String kind}) => _log('game_started', {'kind': _gameKind(kind)});
  void gameCompleted({required String kind}) => _log('game_completed', {'kind': _gameKind(kind)});
  void gameAbandoned({required String kind}) => _log('game_abandoned', {'kind': _gameKind(kind)});
  void bucketItemAdded({required String category}) =>
      _log('bucket_item_added', {'category': _oneOf(category, {'places', 'food', 'experiences', 'dreams'})});
  void bucketItemDone() => _log('bucket_item_done');
  void wrappedViewed() => _log('wrapped_viewed');
  void dateStarted({required String theme}) => _log('date_started', {'theme': _dateTheme(theme)});
  void dateCompleted({required String theme}) => _log('date_completed', {'theme': _dateTheme(theme)});
  void messageSent({required String kind}) => _log('message_sent', {'kind': _oneOf(kind, {'text', 'photo'})});
  void messageUnsent() => _log('message_unsent');
  void chatMuted({required bool muted}) => _log('chat_muted', {'muted': _flag(muted)});
  void letterSent({required String unlockType}) => _log('letter_sent', {'unlock_type': _oneOf(unlockType, {'mood', 'date'})});
  void letterOpened() => _log('letter_opened');
}

final analyticsProvider = Provider<AppAnalytics>((ref) {
  final analytics = ref.watch(firebaseAnalyticsProvider);
  return AppAnalytics((name, parameters) => analytics.logEvent(name: name, parameters: parameters));
});

/// Switches platform collection on or off. Overridden in tests.
final analyticsCollectionProvider = Provider<Future<void> Function(bool)>(
  (ref) => ref.watch(firebaseAnalyticsProvider).setAnalyticsCollectionEnabled,
);

const analyticsPrefKey = 'analytics_enabled';

/// Collect only when the person allows it, and never from debug builds (they would pollute the data).
bool shouldCollectAnalytics({required bool userEnabled, required bool isDebug}) => userEnabled && !isDebug;

/// The "Share anonymous usage data" setting. On by default (a product decision, see docs/ANALYTICS.md).
class AnalyticsEnabled extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async => (await SharedPreferences.getInstance()).getBool(analyticsPrefKey) ?? true;

  Future<void> setEnabled(bool value) async {
    await (await SharedPreferences.getInstance()).setBool(analyticsPrefKey, value);
    state = AsyncData(value);
    await ref.read(analyticsCollectionProvider)(shouldCollectAnalytics(userEnabled: value, isDebug: kDebugMode));
  }
}

final analyticsEnabledProvider = AsyncNotifierProvider<AnalyticsEnabled, bool>(AnalyticsEnabled.new);

/// Called once at launch: turns collection on only if the saved choice (default: on) allows it. If this
/// fails for any reason, collection simply stays off (the manifests disable it by default).
Future<void> applyStoredAnalyticsPreference() async {
  try {
    final enabled = (await SharedPreferences.getInstance()).getBool(analyticsPrefKey) ?? true;
    await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(
      shouldCollectAnalytics(userEnabled: enabled, isDebug: kDebugMode),
    );
  } catch (e) {
    debugPrint('Could not apply the analytics preference: $e');
  }
}
