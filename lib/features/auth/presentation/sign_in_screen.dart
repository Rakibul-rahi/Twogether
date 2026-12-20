import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/router_hold.dart';
import '../../../app/splash_screen.dart';
import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/keyboard_gap.dart';
import '../application/auth_providers.dart';
import '../domain/password_policy.dart';
import '../../onboarding/application/onboarding_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../../../core/theme/app_theme.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key, this.startWithSignUp = true});

  final bool startWithSignUp;

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late bool _isSignUp = widget.startWithSignUp;
  bool _busy = false;

  /// Sent, and waiting for the keyboard to close: a second tap must not send again.
  bool _closing = false;
  bool _showPassword = false;

  /// After the first try the messages follow what is typed, so a corrected field stops complaining.
  bool _tried = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_closing || _busy) return;
    FocusScope.of(context).unfocus(); // first, so the keyboard never hides what is wrong
    if (!_form.currentState!.validate()) return setState(() => _tried = true);
    _closing = true;
    await keyboardClosed(context);
    _closing = false;
    if (!mounted) return;
    setState(() {
      _busy = true;
      _showPassword = false;
    });
    final analytics = ref.read(analyticsProvider);
    final router = ref.read(routerHoldProvider.notifier)..hold();
    final repo = ref.read(authRepositoryProvider);
    try {
      if (_isSignUp) {
        await expectNewAccount();
        await repo.signUp(name: _name.text.trim(), email: _email.text.trim(), password: _password.text);
        analytics.signUp();
      } else {
        await repo.signIn(email: _email.text.trim(), password: _password.text);
        analytics.logIn();
      }
      if (mounted) await _untilReady();
      router.release();
      // The sign-in screen is opened with `push`, and go_router's automatic redirect does not move a pushed
      // screen (see test/app/router_push_redirect_test.dart), so leave explicitly.
      if (mounted) context.go(Routes.home);
    } catch (e, st) {
      router.release();
      if (_isSignUp) await cancelExpectedAccount();
      logHandledError(e, st);
      if (!mounted) return;
      // Only here: after a success the loading screen stays until this screen is gone.
      setState(() => _busy = false);
      showSnack(context, friendlyError(e, action: _isSignUp ? 'create your account' : 'sign in'));
    }
  }

  /// Waits for what the next screen needs (our profile, and whether onboarding is next), so the app doesn't flash
  /// a Home without a partner first. Never for long: the app copes with both arriving later.
  Future<void> _untilReady() async {
    final ready = Completer<void>();
    final sub = ref.listenManual(currentUserProfileProvider, (_, next) {
      if (next.value != null && !ready.isCompleted) ready.complete();
    }, fireImmediately: true);
    try {
      await ready.future.timeout(const Duration(seconds: 10));
      if (mounted) await ref.read(onboardingProvider.future);
    } on TimeoutException {
      // Go on without it.
    } finally {
      sub.close();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_busy) {
      return PopScope(
        canPop: false,
        child: SplashScreen(message: _isSignUp ? 'Creating your account…' : 'Signing you in…'),
      );
    }
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
              child: Form(
              key: _form,
              autovalidateMode: _tried ? AutovalidateMode.always : AutovalidateMode.disabled,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.favorite, size: 56, color: theme.colorScheme.primary),
                  const SizedBox(height: 12),
                  Text('Feel closer, every day.', textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 32),
                  if (_isSignUp) ...[
                    TextFormField(
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'Your name'),
                      maxLength: 60, // matches firestore.rules
                      buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your name' : null,
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: _email,
                    decoration: const InputDecoration(labelText: 'Email'),
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    validator: (v) => (v ?? '').contains('@') ? null : 'Enter a valid email',
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _password,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      helperText: _isSignUp ? 'At least $minNewPasswordLength characters' : null,
                      suffixIcon: IconButton(
                        tooltip: _showPassword ? 'Hide password' : 'Show password',
                        icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                        onPressed: () => setState(() => _showPassword = !_showPassword),
                      ),
                    ),
                    obscureText: !_showPassword,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                    // Keeps the keyboard from learning the password while it is shown.
                    autocorrect: false,
                    enableSuggestions: false,
                    autofillHints: [_isSignUp ? AutofillHints.newPassword : AutofillHints.password],
                    // Older accounts may have a shorter password, so signing in only needs one to be there.
                    validator: (v) => _isSignUp
                        ? newPasswordProblem(v ?? '', email: _email.text)
                        : ((v ?? '').isEmpty ? 'Enter your password' : null),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _submit,
                    child: Text(_isSignUp ? 'Create account' : 'Sign in'),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _isSignUp = !_isSignUp),
                    child: Text(_isSignUp ? 'I already have an account' : 'Create a new account'),
                  ),
                  if (!_isSignUp)
                    TextButton(
                      onPressed: () async {
                        if (!_email.text.contains('@')) return showSnack(context, 'Enter your email first');
                        final sent = await guarded(
                          context,
                          () => ref.read(authRepositoryProvider).sendPasswordReset(_email.text.trim()),
                          action: 'send the reset email',
                        );
                        if (sent && context.mounted) {
                          showSnack(context, 'If that email has an account, a reset link is on its way.');
                        }
                      },
                      child: const Text('Forgot password?'),
                    ),
                ],
              ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
