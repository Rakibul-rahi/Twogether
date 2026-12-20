import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const _channel = MethodChannel('couple/keyboard');

/// Waits until the keyboard has finished closing, so a screen change does not interrupt it. Never for long.
Future<void> keyboardClosed(BuildContext context) async {
  final view = View.of(context);
  for (var i = 0; i < 20 && view.viewInsets.bottom > 0; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

/// On some Android phones Flutter can miss that the keyboard closed, and every screen keeps an empty lower half.
/// While there is room for a keyboard that does not move, this asks Android whether the keyboard is really there;
/// if not, MainActivity hands Flutter the right insets.
class KeyboardGapGuard extends StatefulWidget {
  const KeyboardGapGuard({super.key, required this.child});

  final Widget child;

  @override
  State<KeyboardGapGuard> createState() => _KeyboardGapGuardState();
}

class _KeyboardGapGuardState extends State<KeyboardGapGuard> {
  static const _every = Duration(seconds: 1);

  Timer? _timer;
  double _last = 0;

  /// Checks in a row that found the gap without a keyboard.
  int _stuck = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (defaultTargetPlatform != TargetPlatform.android) return;
    if (MediaQuery.viewInsetsOf(context).bottom > 0) {
      _timer ??= Timer.periodic(_every, (_) => _check());
    } else {
      _timer?.cancel();
      _timer = null;
      _last = 0;
      _stuck = 0;
    }
  }

  Future<void> _check() async {
    final gap = View.of(context).viewInsets.bottom;
    if (gap != _last) {
      // Still opening or closing.
      _last = gap;
      _stuck = 0;
      return;
    }
    try {
      // First the normal way; if the gap is still there at the next check, past Flutter's own listener.
      final hidden = await _channel.invokeMethod<bool>('refresh', _stuck > 0);
      _stuck = hidden == true ? _stuck + 1 : 0;
    } on MissingPluginException {
      _timer?.cancel();
    } on PlatformException {
      // Best effort: the next check tries again.
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
