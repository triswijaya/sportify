import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/state/auth_providers.dart';
import '../../chat/state/chat_controller.dart';
import '../../chat/state/chat_providers.dart';
import '../../chat/ui/chat_tab.dart';
import '../../profile/state/profile_providers.dart';
import '../../swipe/ui/swipe_page.dart';

/// The app once signed in and onboarded: four tabs under one bottom bar.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  var _index = 0;

  @override
  void initState() {
    super.initState();
    // Messages written before the app was closed, or while offline, go out now.
    ref.read(chatOutboxProvider).kick();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack keeps every tab alive, so the swipe deck is not reloaded when you come back to it.
      body: IndexedStack(
        index: _index,
        children: const [
          SwipePage(),
          _ComingSoon(icon: Icons.event, name: 'Open Play'),
          ChatTab(),
          _ProfileTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          setState(() => _index = i);
          // The tabs stay alive, so a match made since the last visit would not show up by itself.
          if (i == 2) ref.invalidate(conversationsProvider);
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.style_outlined), selectedIcon: Icon(Icons.style), label: 'Swipe'),
          NavigationDestination(icon: Icon(Icons.event_outlined), selectedIcon: Icon(Icons.event), label: 'Open Play'),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble),
            label: 'Chat',
          ),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

// shortcut: placeholder for tabs that are not built yet, replaced as each feature lands
class _ComingSoon extends StatelessWidget {
  const _ComingSoon({required this.icon, required this.name});

  final IconData icon;
  final String name;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text('$name is coming soon'),
          ],
        ),
      ),
    );
  }
}

// shortcut: only who you are and Sign out until the profile screen is built
class _ProfileTab extends ConsumerWidget {
  const _ProfileTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(myProfileProvider).value;
    return SafeArea(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person, size: 56, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            if (profile != null) ...[
              Text(profile.displayName, style: Theme.of(context).textTheme.titleLarge),
              Text('@${profile.username}'),
              const SizedBox(height: 20),
            ],
            OutlinedButton.icon(
              onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}
