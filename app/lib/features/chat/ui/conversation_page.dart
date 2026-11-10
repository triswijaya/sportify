import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    final theme = Theme.of(context);
    final provider = chatControllerProvider(widget.otherId);
    final state = ref.watch(provider);
    final controller = ref.read(provider.notifier);

    final Widget body;
    if (state.messages.isNotEmpty) {
      // reverse: the list starts at the bottom, so the newest message is in view.
      final list = ListView.builder(
        reverse: true,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        itemCount: state.messages.length,
        itemBuilder: (context, index) {
          final message = state.messages[state.messages.length - 1 - index];
          return _Bubble(message: message, onDiscard: () => controller.discard(message.clientId));
        },
      );
      body = Column(
        children: [
          if (state.offline) _OfflineBanner(onRetry: controller.reload),
          Expanded(child: list),
        ],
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
              key: const Key('conversation-retry'),
              onPressed: controller.reload,
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    } else {
      body = Center(child: Text('Say hi to ${widget.name}', style: theme.textTheme.titleMedium));
    }

    return Scaffold(
      appBar: AppBar(title: Text(widget.name)),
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
                      key: const Key('message-input'),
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
                      key: const Key('send'),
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

/// Shown when the server cannot be reached and what is on screen is the saved copy.
class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      key: const Key('offline-banner'),
      color: scheme.tertiary.withValues(alpha: 0.35),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            const Icon(Icons.cloud_off, size: 16),
            const SizedBox(width: 8),
            const Expanded(child: Text('Offline. Showing saved messages.', style: TextStyle(fontSize: 13))),
            TextButton(key: const Key('offline-retry'), onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.onDiscard});

  final ChatMessage message;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mine = message.mine;
    final failed = message.status == SendStatus.failed;

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Column(
            crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Container(
                key: Key('msg-${message.clientId}'),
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
              if (message.status == SendStatus.sending)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.schedule,
                    key: Key('sending-${message.clientId}'),
                    size: 13,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
              if (message.status == SendStatus.queued) _QueuedNote(clientId: message.clientId),
              if (failed) _FailedNote(message: message, onDiscard: onDiscard),
            ],
          ),
        ),
      ),
    );
  }
}

/// A message that could not reach the server. It is kept on the device and goes out by
/// itself when the connection returns, so there is nothing for the person to do.
class _QueuedNote extends StatelessWidget {
  const _QueuedNote({required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55);
    return Padding(
      key: Key('queued-$clientId'),
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule, size: 13, color: muted),
          const SizedBox(width: 4),
          Text('Waiting for connection', style: TextStyle(color: muted, fontSize: 12)),
        ],
      ),
    );
  }
}

/// A message the server refused. Sending it again would be refused again, so the only
/// choice is to remove it.
class _FailedNote extends StatelessWidget {
  const _FailedNote({required this.message, required this.onDiscard});

  final ChatMessage message;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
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
          const SizedBox(width: 8),
          InkWell(
            key: Key('discard-${message.clientId}'),
            onTap: onDiscard,
            child: Text(
              'Discard',
              style: TextStyle(color: error, fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
