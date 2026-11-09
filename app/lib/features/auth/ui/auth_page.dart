import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_repository.dart';
import '../state/auth_providers.dart';

/// Sign in or sign up. One form, two modes.
class AuthPage extends ConsumerStatefulWidget {
  const AuthPage({super.key});

  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _signUp = false;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final controller = ref.read(authControllerProvider.notifier);
    final email = _email.text.trim();
    final password = _password.text;
    _signUp
        ? controller.signUp(email: email, password: password)
        : controller.signIn(email: email, password: password);
  }

  void _toggleMode() {
    ref.read(authControllerProvider.notifier).clear();
    setState(() => _signUp = !_signUp);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = ref.watch(authControllerProvider);
    final failure = auth.error;
    final info = auth.value;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Sportify',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.displaySmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Move Better. Play Together.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 32),
                    TextFormField(
                      key: const Key('email'),
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(labelText: 'Email'),
                      validator: (v) => _emailPattern.hasMatch(v?.trim() ?? '') ? null : 'Enter a valid email',
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const Key('password'),
                      controller: _password,
                      obscureText: true,
                      textInputAction: TextInputAction.done,
                      autofillHints: [_signUp ? AutofillHints.newPassword : AutofillHints.password],
                      onFieldSubmitted: (_) => auth.isLoading ? null : _submit(),
                      decoration: const InputDecoration(labelText: 'Password'),
                      // Same minimum as the server (supabase/config.toml), so the user is told before the request.
                      validator: (v) => (v ?? '').length >= 6 ? null : 'Password must be at least 6 characters',
                    ),
                    const SizedBox(height: 16),
                    if (failure is AuthFailure)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(failure.message, style: TextStyle(color: theme.colorScheme.error)),
                      )
                    else if (auth.hasError)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text('Something went wrong. Try again.', style: TextStyle(color: theme.colorScheme.error)),
                      ),
                    if (info != null)
                      Padding(
                        key: const Key('info'),
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(info),
                      ),
                    FilledButton(
                      key: const Key('submit'),
                      onPressed: auth.isLoading ? null : _submit,
                      child: auth.isLoading
                          ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(_signUp ? 'Create account' : 'Sign in'),
                    ),
                    TextButton(
                      key: const Key('toggle-mode'),
                      onPressed: auth.isLoading ? null : _toggleMode,
                      child: Text(_signUp ? 'Already have an account? Sign in' : "Don't have an account? Create one"),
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
