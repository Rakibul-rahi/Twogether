import 'package:flutter_riverpod/flutter_riverpod.dart';

/// "Play in sync" during a call: with it on, the next round only starts once my partner has answered the
/// current one too, so the two of us go through the games at the same moment. On by default in a call and
/// off the call's end of memory (it isn't saved): outside a call games are always played at your own pace.
class PlayInSync extends Notifier<bool> {
  @override
  bool build() => true;

  void set(bool on) => state = on;
}

final playInSyncProvider = NotifierProvider<PlayInSync, bool>(PlayInSync.new);

/// Whether "Next round" has to wait for my partner: in a call, with sync on, before their answer is in, and
/// I haven't chosen to carry on without them.
bool mustWaitForPartner({
  required bool inCall,
  required bool sync,
  required bool partnerAnswered,
  required bool dontWait,
}) => inCall && sync && !partnerAnswered && !dontWait;
