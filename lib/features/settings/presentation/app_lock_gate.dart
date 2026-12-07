import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _prefKey = 'app_lock_enabled';

class AppLockEnabled extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async => (await SharedPreferences.getInstance()).getBool(_prefKey) ?? false;

  Future<void> setEnabled(bool value) async {
    if (value && !await authenticateUser()) return;
    await (await SharedPreferences.getInstance()).setBool(_prefKey, value);
    state = AsyncData(value);
  }
}

final appLockEnabledProvider = AsyncNotifierProvider<AppLockEnabled, bool>(AppLockEnabled.new);

Future<bool> authenticateUser() async {
  try {
    return await LocalAuthentication().authenticate(localizedReason: 'Unlock your private space');
  } catch (_) {
    return false;
  }
}

/// Covers the app with a lock screen on launch and whenever it returns from the background.
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate> with WidgetsBindingObserver {
  bool _unlocked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) setState(() => _unlocked = false);
  }

  Future<void> _unlock() async {
    if (await authenticateUser()) setState(() => _unlocked = true);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(appLockEnabledProvider).value ?? false;
    if (!enabled || _unlocked) return widget.child;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, size: 56),
            const SizedBox(height: 16),
            FilledButton.icon(onPressed: _unlock, icon: const Icon(Icons.fingerprint), label: const Text('Unlock')),
          ],
        ),
      ),
    );
  }
}
