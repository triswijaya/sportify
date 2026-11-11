import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    final theme = Theme.of(context);
    final provider = gameChatControllerProvider(widget.gameId);
    final state = ref.watch(provider);
    final controller = ref.read(provider.notifier);

    final Widget body;
    if (state.messages.isNotEmpty) {
      // reverse: the list starts at the bottom, so the newest message is in view.
      body = ListView.builder(
        reverse: true,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        itemCount: state.messages.length,
        itemBuilder: (context, index) {
          final message = state.messages[state.messages.length - 1 - index];
          return _Bubble(
            message: message,
            name: state.nameOf(message.senderId),
            onRetry: () => controller.retry(message.clientId),
            onDiscard: () => controller.discard(message.clientId),
          );
        },
      );
    } else if (state.loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (state.error != null) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(state.error!),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('game-chat-retry'),
              onPressed: controller.reload,
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    } else {
      body = Center(child: Text('Say hi to the team', style: theme.textTheme.titleMedium));
    }

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          Expanded(child: body),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('game-message-input'),
                      controller: _text,
                      focusNode: _focus,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 2000,
                      textInputAction: TextInputAction.send,
                      textCapitalization: TextCapitalization.sentences,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Message',
                        counterText: '',
                        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(24))),
                      ),
                    ),
                  ),
                  // Off until there is something to send; follows the text as it is typed.
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _text,
                    builder: (context, value, _) => IconButton(
                      key: const Key('game-send'),
                      tooltip: 'Send',
                      onPressed: value.text.trim().isEmpty ? null : _send,
                      icon: const Icon(Icons.send),
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.name, required this.onRetry, required this.onDiscard});

  final GameChatMessage message;
  final String name;
  final VoidCallback onRetry;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mine = message.mine;
    final failed = message.status == GameSendStatus.failed;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.55);

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Column(
            crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              // In a group, who said it matters; my own messages need no name.
              if (!mine)
                Padding(
                  padding: const EdgeInsets.only(left: 6, bottom: 2),
                  child: Text(
                    name,
                    style: TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              Container(
                key: Key('game-msg-${message.clientId}'),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: mine ? theme.colorScheme.primary : Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(mine ? 18 : 4),
                    bottomRight: Radius.circular(mine ? 4 : 18),
                  ),
                  border: mine ? null : Border.all(color: theme.colorScheme.onSurface.withValues(alpha: 0.12)),
                ),
                child: Text(
                  message.body,
                  style: TextStyle(color: mine ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface),
                ),
              ),
              if (message.status == GameSendStatus.sending)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(Icons.schedule, key: Key('game-sending-${message.clientId}'), size: 13, color: muted),
                ),
              if (failed) _FailedNote(message: message, onRetry: onRetry, onDiscard: onDiscard),
            ],
          ),
        ),
      ),
    );
  }
}

/// A message that did not go: why, and what can be done. A refused message would be refused
/// again, so it can only be removed; one lost to the connection can be sent again.
class _FailedNote extends StatelessWidget {
  const _FailedNote({required this.message, required this.onRetry, required this.onDiscard});

  final GameChatMessage message;
  final VoidCallback onRetry;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    Widget action(Key key, String label, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(left: 8),
      child: InkWell(
        key: key,
        onTap: onTap,
        child: Text(
          label,
          style: TextStyle(color: error, fontSize: 12, fontWeight: FontWeight.bold),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline, size: 14, color: error),
          const SizedBox(width: 4),
          Flexible(
            child: Text(message.failure ?? 'Not sent.', style: TextStyle(color: error, fontSize: 12)),
          ),
          if (message.retryable) action(Key('game-retry-${message.clientId}'), 'Retry', onRetry),
          action(Key('game-discard-${message.clientId}'), 'Discard', onDiscard),
        ],
      ),
    );
  }
}
