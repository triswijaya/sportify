import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/chat_ui.dart';
import '../../../core/theme.dart';
import '../state/game_chat_controller.dart';

/// The chat of one game: everyone in it, newest message at the bottom.
class GameChatPage extends ConsumerStatefulWidget {
  const GameChatPage({super.key, required this.gameId, required this.title});

  final String gameId;
  final String title;

  @override
  ConsumerState<GameChatPage> createState() => _GameChatPageState();
}

class _GameChatPageState extends ConsumerState<GameChatPage> {
  final _text = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _send() {
    final text = _text.text;
    if (text.trim().isEmpty) return;
    _text.clear();
    _focus.requestFocus(); // keep the keyboard up for the next message
    ref.read(gameChatControllerProvider(widget.gameId).notifier).send(text);
  }

  @override
  Widget build(BuildContext context) {
    final provider = gameChatControllerProvider(widget.gameId);
    final state = ref.watch(provider);
    final controller = ref.read(provider.notifier);

    final Widget body;
    if (state.messages.isNotEmpty) {
      final messages = state.messages;
      // reverse: the list starts at the bottom, so the newest message is in view.
      final list = ListView.builder(
        reverse: true,
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        // One more item at the top for the button, when there is more to load.
        itemCount: messages.length + (state.hasOlder ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == messages.length) {
            return OlderMessagesButton(
              loading: state.loadingOlder,
              failed: state.olderFailed,
              onPressed: controller.loadOlder,
            );
          }
          final at = messages.length - 1 - index;
          final message = messages[at];
          final time = message.createdAt.toLocal();
          final newDay = startsNewDay(time, at == 0 ? null : messages[at - 1].createdAt.toLocal());
          return Column(
            children: [
              if (newDay) DayDivider(time),
              ChatBubble(
                keyPrefix: 'game-',
                clientId: message.clientId,
                body: message.body,
                time: message.createdAt,
                mine: message.mine,
                // In a group, who said it matters; my own messages need no name.
                name: state.nameOf(message.senderId),
                showName: true,
                status: switch (message.status) {
                  GameSendStatus.sent => BubbleStatus.sent,
                  GameSendStatus.sending => BubbleStatus.sending,
                  GameSendStatus.queued => BubbleStatus.queued,
                  GameSendStatus.failed => BubbleStatus.failed,
                },
                failure: message.failure,
                onDiscard: () => controller.discard(message.clientId),
              ),
            ],
          );
        },
      );
      body = Column(
        children: [
          if (state.offline) OfflineBanner(onRetry: controller.reload),
          Expanded(child: list),
        ],
      );
    } else if (state.loading) {
      body = const Center(child: CircularProgressIndicator(color: SportifyColors.lime));
    } else if (state.error != null) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(state.error!, style: const TextStyle(color: SportifyColors.cream)),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('game-chat-retry'),
              style: FilledButton.styleFrom(backgroundColor: SportifyColors.lime, foregroundColor: SportifyColors.navy),
              onPressed: controller.reload,
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    } else {
      body = const Center(
        child: Text(
          'Say hi to the team',
          style: TextStyle(color: SportifyColors.cream, fontSize: 16, fontWeight: FontWeight.w600),
        ),
      );
    }

    return ChatScaffold(
      header: ChatHeader(title: widget.title, subtitle: 'Game chat'),
      body: body,
      input: ChatInput(
        controller: _text,
        focusNode: _focus,
        onSend: _send,
        inputKey: const Key('game-message-input'),
        sendKey: const Key('game-send'),
      ),
    );
  }
}
