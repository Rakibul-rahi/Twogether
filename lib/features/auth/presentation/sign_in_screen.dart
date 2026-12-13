import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/widgets/async_value_view.dart';
import '../application/auth_providers.dart';
import '../../onboarding/application/onboarding_providers.dart';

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

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final repo = ref.read(authRepositoryProvider);
    try {
      if (_isSignUp) {
        await expectNewAccount();
        await repo.signUp(name: _name.text.trim(), email: _email.text.trim(), password: _password.text);
        ref.read(analyticsProvider).signUp();
      } else {
        await repo.signIn(email: _email.text.trim(), password: _password.text);
        ref.read(analyticsProvider).logIn();
      }
      // The sign-in screen is opened with `push`, and go_router's automatic redirect does not move a pushed
      // screen (see test/app/router_push_redirect_test.dart), so leave explicitly.
      if (mounted) context.go(Routes.home);
    } catch (e, st) {
      if (_isSignUp) await cancelExpectedAccount();
      logHandledError(e, st);
      if (mounted) showSnack(context, friendlyError(e, action: _isSignUp ? 'create your account' : 'sign in'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _form,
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
                      validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your name' : null,
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: _email,
                    decoration: const InputDecoration(labelText: 'Email'),
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    validator: (v) => (v ?? '').contains('@') ? null : 'Enter a valid email',
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _password,
                    decoration: const InputDecoration(labelText: 'Password'),
                    obscureText: true,
                    autofillHints: const [AutofillHints.password],
                    validator: (v) => (v ?? '').length >= 6 ? null : 'At least 6 characters',
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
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
                        if (sent && context.mounted) showSnack(context, 'Password reset email sent');
                      },
                      child: const Text('Forgot password?'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
