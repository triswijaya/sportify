import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/responsive.dart';
import '../../../core/theme.dart';
import '../../chat/state/chat_controller.dart';
import '../../chat/state/chat_providers.dart';
import '../../chat/ui/chat_tab.dart';
import '../../chat/ui/conversation_page.dart';
import '../../dashboard/ui/dashboard_tab.dart';
import '../../open_play/state/game_chat_providers.dart';
import '../../open_play/state/open_play_controller.dart';
import '../../open_play/ui/game_chat_page.dart';
import '../../open_play/ui/open_play_tab.dart';
import '../../push/data/push_service.dart';
import '../../push/state/push_registrar.dart';
import '../../profile/ui/profile_tab.dart';
import '../../swipe/ui/swipe_page.dart';
import '../state/home_tab.dart';

/// The app once signed in and onboarded: five places, under a bottom bar on a phone and beside the content on
/// anything wider.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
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
    // The tabs stay alive, so a match made since the last visit would not show up by itself.
    ref.listen(homeTabProvider, (_, tab) {
      if (tab == AppTab.chat) ref.invalidate(conversationsProvider);
    });

    final tab = ref.watch(homeTabProvider);
    void select(AppTab t) => ref.read(homeTabProvider.notifier).select(t);

    // IndexedStack keeps every tab alive, so the swipe deck is not reloaded when you come back to it.
    final body = IndexedStack(
      index: tab.index,
      children: [for (final t in AppTab.values) _Page(tab: t)],
    );

    final window = context.windowClass;
    if (window == WindowClass.compact) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final tight = MediaQuery.sizeOf(context).width < 360 || scale > 1.3;
      return Scaffold(
        body: body,
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab.index,
          // Five labels do not fit a narrow screen or large text: only the chosen one is named.
          labelBehavior: tight ? NavigationDestinationLabelBehavior.onlyShowSelected : null,
          onDestinationSelected: (i) => select(AppTab.values[i]),
          destinations: [
            for (final d in _destinations)
              NavigationDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selectedIcon), label: d.label),
          ],
        ),
      );
    }

    // A tablet, or a phone on its side: the bar moves to the edge, where thumbs rest and the screen is wide.
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            NavigationRail(
              selectedIndex: tab.index,
              extended: window == WindowClass.expanded,
              labelType: window == WindowClass.expanded ? NavigationRailLabelType.none : NavigationRailLabelType.all,
              onDestinationSelected: (i) => select(AppTab.values[i]),
              leading: const Padding(
                padding: EdgeInsets.only(top: 12, bottom: 16),
                child: Text(
                  'Sportify',
                  style: TextStyle(color: SportifyColors.darkGreen, fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              destinations: [
                for (final d in _destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: Text(d.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

typedef _Destination = ({IconData icon, IconData selectedIcon, String label});

const _destinations = <_Destination>[
  (icon: Icons.home_outlined, selectedIcon: Icons.home, label: 'Home'),
  (icon: Icons.style_outlined, selectedIcon: Icons.style, label: 'Swipe'),
  (icon: Icons.event_outlined, selectedIcon: Icons.event, label: 'Open Play'),
  (icon: Icons.chat_bubble_outline, selectedIcon: Icons.chat_bubble, label: 'Chat'),
  (icon: Icons.person_outline, selectedIcon: Icons.person, label: 'Profile'),
];

/// One tab, as wide as it is comfortable: on a tablet a swipe card or a chat list does not stretch across
/// the whole window. The dashboard sets its own width, because its header runs edge to edge.
class _Page extends StatelessWidget {
  const _Page({required this.tab});

  final AppTab tab;

  @override
  Widget build(BuildContext context) {
    final page = switch (tab) {
      AppTab.home => const DashboardTab(),
      AppTab.swipe => const SwipePage(),
      AppTab.openPlay => const OpenPlayTab(),
      AppTab.chat => const ChatTab(),
      AppTab.profile => const ProfileTab(),
    };
    final width = switch (tab) {
      AppTab.home => null,
      AppTab.swipe => 560.0,
      AppTab.openPlay => 820.0,
      AppTab.chat => 820.0,
      AppTab.profile => 680.0,
    };
    if (width == null) return page;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: page,
      ),
    );
  }
}
