import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/firebase/firebase_providers.dart';
import '../../home_widget/home_widget_sync.dart';

/// Wipes what this phone keeps about the person once their account is deleted: the home-screen widget
/// (partner name, picture), saved settings and choices, and the Analytics id. Best effort, step by step:
/// the account is already gone, so a failed step is only logged.
final clearThisDeviceProvider = Provider<Future<void> Function()>((ref) {
  final bridge = ref.watch(widgetBridgeProvider);
  final analytics = ref.watch(firebaseAnalyticsProvider);
  return () async {
    final steps = <String, Future<void> Function()>{
      'widget': () => syncWidget(
        bridge: bridge,
        fetchImage: (_) async => null,
        content: null,
        partnerName: 'Your partner',
        countdown: visitCountdown(null, DateTime.now()),
      ),
      'preferences': () async =>
          (await SharedPreferences.getInstance()).clear(),
      'analytics': analytics.resetAnalyticsData,
    };
    for (final MapEntry(key: name, value: step) in steps.entries) {
      try {
        await step().timeout(const Duration(seconds: 5));
      } catch (e) {
        debugPrint('Clearing $name after account deletion failed: $e');
      }
    }
  };
});
