import 'package:flutter_riverpod/flutter_riverpod.dart';

/// True while a screen finishes something that changes who we are (creating an account, joining a partner) and
/// will navigate by itself afterwards. Firebase reports the new user or couple before that work is done, and the
/// router must not react to it halfway. Release it before navigating, or the redirects won't apply.
class RouterHold extends Notifier<bool> {
  @override
  bool build() => false;

  void hold() => state = true;
  void release() => state = false;
}

final routerHoldProvider = NotifierProvider<RouterHold, bool>(RouterHold.new);
