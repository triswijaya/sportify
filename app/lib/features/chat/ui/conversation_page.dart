import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/chat_ui.dart';
import '../../../core/theme.dart';
import '../state/chat_controller.dart';

/// One conversation: the messages, newest at the bottom, and the box to write in.
class ConversationPage extends ConsumerStatefulWidget {
  const ConversationPage({super.key, required this.otherId, required this.name});

  final String otherId;
  final String name;

  @override
  ConsumerState<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends ConsumerState<ConversationPage> {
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
    ref.read(chatControllerProvider(widget.otherId).notifier).send(text);
  }

  @override
  Widget build(BuildContext context) {
    final provider = chatControllerProvider(widget.otherId);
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
                keyPrefix: '',
                clientId: message.clientId,
                body: message.body,
                time: message.createdAt,
                mine: message.mine,
                name: widget.name,
                status: switch (message.status) {
                  SendStatus.sent => BubbleStatus.sent,
                  SendStatus.sending => BubbleStatus.sending,
                  SendStatus.queued => BubbleStatus.queued,
                  SendStatus.failed => BubbleStatus.failed,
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
          if (state.offline) _OfflineBanner(onRetry: controller.reload),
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
              key: const Key('conversation-retry'),
              style: FilledButton.styleFrom(backgroundColor: SportifyColors.lime, foregroundColor: SportifyColors.navy),
              onPressed: controller.reload,
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    } else {
      body = Center(
        child: Text(
          'Say hi to ${widget.name}',
          style: const TextStyle(color: SportifyColors.cream, fontSize: 16, fontWeight: FontWeight.w600),
        ),
      );
    }

    return ChatScaffold(
      header: ChatHeader(title: widget.name),
      body: body,
      input: ChatInput(
        controller: _text,
        focusNode: _focus,
        onSend: _send,
        inputKey: const Key('message-input'),
        sendKey: const Key('send'),
      ),
    );
  }
}

/// Shown when the server cannot be reached and what is on screen is the saved copy.
class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const Key('offline-banner'),
      color: SportifyColors.lime.withValues(alpha: 0.14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          children: [
            const Icon(Icons.cloud_off, size: 16, color: SportifyColors.lime),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Offline. Showing saved messages.',
                style: TextStyle(color: SportifyColors.cream, fontSize: 13),
              ),
            ),
            TextButton(
              key: const Key('offline-retry'),
              style: TextButton.styleFrom(foregroundColor: SportifyColors.lime),
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
