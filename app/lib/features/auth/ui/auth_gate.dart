import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../home/ui/home_page.dart';
import '../../intro/state/intro_providers.dart';
import '../../intro/ui/intro_page.dart';
import '../../onboarding/ui/onboarding_page.dart';
import '../../profile/state/profile_providers.dart';
import '../state/auth_providers.dart';
import 'auth_page.dart';

/// Decides what to show from the session and the profile:
/// signed out, then the sign-in page; signed in without a profile, then
/// onboarding; signed in with a profile, then the app. Because it watches both,
/// signing in, signing out, finishing onboarding or an expired session move the
/// user automatically; no screen has to navigate by hand.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(sessionProvider)
        .when(
          data: (session) => session == null ? const _SignedOut() : const _ProfileGate(),
          loading: () => const _Splash(),
          // If the session cannot be read, signing in again is the safe way forward.
          error: (_, _) => const AuthPage(),
        );
  }
}

/// The four intro screens the first time, then the sign-in page. A person who is already signed in never sees them.
class _SignedOut extends ConsumerWidget {
  const _SignedOut();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(introSeenProvider)
        .when(
          data: (seen) => seen ? const AuthPage() : const IntroPage(),
          loading: () => const _Splash(),
          // If the flag cannot be read, skip the intro rather than block the way in.
          error: (_, _) => const AuthPage(),
        );
  }
}

class _ProfileGate extends ConsumerWidget {
  const _ProfileGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(myProfileProvider)
        .when(
          data: (profile) => profile == null ? const OnboardingPage() : const HomePage(),
          loading: () => const _Splash(),
          error: (_, _) => Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Could not load your profile.'),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: () => ref.invalidate(myProfileProvider), child: const Text('Try again')),
                    // Never leave the user stuck on an error screen.
                    TextButton(
                      onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
                      child: const Text('Sign out'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}
