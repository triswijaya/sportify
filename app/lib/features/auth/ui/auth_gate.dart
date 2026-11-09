import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../home/ui/home_page.dart';
import '../state/auth_providers.dart';
import 'auth_page.dart';

/// Shows the sign-in page or the app, depending on the session. Because it
/// watches the session, signing in, signing out or an expired session moves the
/// user automatically; no screen has to navigate by hand.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(sessionProvider).when(
          data: (session) => session == null ? const AuthPage() : const HomePage(),
          loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
          // If the session cannot be read, signing in again is the safe way forward.
          error: (_, _) => const AuthPage(),
        );
  }
}
