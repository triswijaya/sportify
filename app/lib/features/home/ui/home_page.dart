import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/snack.dart';
import '../../../core/theme.dart';
import '../../ai_trainer/ui/ai_trainer_page.dart';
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
import '../../profile/state/profile_providers.dart';
import '../../profile/ui/profile_tab.dart';
import '../../swipe/ui/swipe_page.dart';
import '../state/home_tab.dart';
import 'floating_nav.dart';

/// The app once signed in and onboarded: the dashboard, swipe and profile under a floating bar, with Open Play
/// and Chat one tap away from the dashboard.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Messages written before the app was closed, or while offline, go out now.
    ref.read(chatOutboxProvider).kick();
    ref.read(gameChatOutboxProvider).kick();
    // Notifications: allow them and tell the server which device this is. Never throws.
    unawaited(ref.read(pushRegistrarProvider).start());
    // Coming back to the app is the usual moment the connection is back.
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(ref.read(pushRegistrarProvider).retry()));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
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
    final name = ref.watch(myProfileProvider.select((p) => p.value?.displayName)) ?? '';

    // Open Play and Chat are reached from the dashboard, so the bar keeps Dashboard lit while they show.
    final selected = switch (tab) {
      AppTab.swipe => NavItem.swipe,
      AppTab.profile => NavItem.profile,
      _ => NavItem.dashboard,
    };
    void select(NavItem item) {
      switch (item) {
        case NavItem.aiTrainer:
          Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const AiTrainerPage()));
        case NavItem.socials:
          showNotice(context, 'Socials segera hadir.');
        case NavItem.swipe:
          ref.read(homeTabProvider.notifier).select(AppTab.swipe);
        case NavItem.dashboard:
          ref.read(homeTabProvider.notifier).select(AppTab.home);
        case NavItem.profile:
          ref.read(homeTabProvider.notifier).select(AppTab.profile);
      }
    }

    // IndexedStack keeps every tab alive, so the swipe deck is not reloaded when you come back to it.
    // Navy all the way across: on a tablet the pages are narrower than the window, and the sides must not show cream.
    return Scaffold(
      backgroundColor: SportifyColors.navy,
      body: Stack(
        children: [
          IndexedStack(
            index: tab.index,
            children: [for (final t in AppTab.values) _Page(tab: t)],
          ),
          FloatingNav(
            selected: selected,
            onSelect: select,
            initial: name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase(),
          ),
        ],
      ),
    );
  }
}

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
    // Every page keeps clear of the floating bar on its own.
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: page,
      ),
    );
  }
}
