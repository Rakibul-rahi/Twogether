import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

import '../couple/application/couple_providers.dart';
import '../moments/application/moments_providers.dart';

/// Must match the App Group configured for the iOS widget extension.
const _iOSAppGroup = 'group.com.couple.couple';
const _androidProvider = 'CoupleWidgetProvider';
const _iOSWidget = 'CoupleWidget';

/// Pushes partner name, visit countdown and latest moment to the home-screen widget
/// whenever they change.
final homeWidgetSyncProvider = Provider<void>((ref) {
  final partner = ref.watch(partnerProfileProvider).value;
  final couple = ref.watch(currentCoupleProvider).value;
  final latest = ref.watch(latestPartnerMomentProvider).value;

  Future<void> sync() async {
    await HomeWidget.setAppGroupId(_iOSAppGroup);
    final visit = couple?.nextVisitAt;
    final days = visit?.difference(DateTime.now()).inDays;
    await Future.wait([
      HomeWidget.saveWidgetData<String>('partner_name', partner?.firstName ?? 'Your partner'),
      HomeWidget.saveWidgetData<String>(
        'visit_countdown',
        days == null || days < 0 ? 'Set your next visit' : days == 0 ? 'Together today 💛' : '$days days until we meet',
      ),
      HomeWidget.saveWidgetData<String>('latest_caption', latest?.caption ?? (latest == null ? '' : 'New moment 📸')),
      // TODO: download the latest photo to a file and save its path so the widget can show the picture.
      HomeWidget.saveWidgetData<String>('latest_media_url', latest?.mediaUrl ?? ''),
    ]);
    await HomeWidget.updateWidget(androidName: _androidProvider, iOSName: _iOSWidget);
  }

  sync().catchError((_) {});
});
