import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../chat/state/chat_controller.dart';
import '../../chat/state/chat_providers.dart';
import '../../chat/ui/chat_tab.dart';
import '../../chat/ui/conversation_page.dart';
import '../../open_play/state/game_chat_providers.dart';
import '../../open_play/state/open_play_controller.dart';
import '../../open_play/ui/game_chat_page.dart';
import '../../open_play/ui/open_play_tab.dart';
import '../../push/data/push_service.dart';
import '../../push/state/push_registrar.dart';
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
    ref.read(gameChatOutboxProvider).kick();
    // Notifications: allow them and tell the server which device this is. Never throws.
    unawaited(ref.read(pushRegistrarProvider).start());
  }

  /// A tapped notification opens the chat it was about.
  void _open(PushTarget target) {
    final page = switch (target) {
      GameChatTarget(:final gameId) => GameChatPage(
        gameId: gameId,
        title:
            ref.read(openPlayControllerProvider).games.where((g) => g.id == gameId).firstOrNull?.title ?? 'Game chat',
      ),
      DirectChatTarget(:final otherId) => ConversationPage(
        otherId: otherId,
        name:
            ref.read(conversationsProvider).value?.where((c) => c.otherId == otherId).firstOrNull?.displayName ??
            'Chat',
      ),
    };
    Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(pushTapsProvider, (_, tap) {
      final target = tap.value;
      if (target != null) _open(target);
    });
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
