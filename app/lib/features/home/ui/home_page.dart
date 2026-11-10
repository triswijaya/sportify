import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../chat/state/chat_controller.dart';
import '../../chat/state/chat_providers.dart';
import '../../chat/ui/chat_tab.dart';
import '../../open_play/ui/open_play_tab.dart';
import '../../profile/ui/profile_tab.dart';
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
          OpenPlayTab(),
          ChatTab(),
          ProfileTab(),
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
