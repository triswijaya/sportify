import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/state/auth_providers.dart';
import '../data/chat_models.dart';
import '../state/chat_controller.dart';
import 'conversation_page.dart';

/// The chat list: everyone you matched with, the most recent conversation first.
class ChatTab extends ConsumerWidget {
  const ChatTab({super.key});

  Future<void> _open(BuildContext context, WidgetRef ref, Conversation c) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ConversationPage(otherId: c.otherId, name: c.displayName)),
    );
    // The latest message of this conversation may have changed while you were in it.
    ref.invalidate(conversationsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final me = ref.watch(currentUserIdProvider);

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Text('Chats', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          ),
          Expanded(
            child: ref.watch(conversationsProvider).when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (_, _) => Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Could not load your chats.'),
                        const SizedBox(height: 12),
                        FilledButton(
                          key: const Key('chats-retry'),
                          onPressed: () => ref.invalidate(conversationsProvider),
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
                  ),
                  data: (chats) => chats.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.chat_bubble_outline, size: 56, color: theme.colorScheme.primary),
                              const SizedBox(height: 12),
                              const Text('No matches yet. Keep swiping!'),
                            ],
                          ),
                        )
                      : ListView.separated(
                          itemCount: chats.length,
                          separatorBuilder: (_, _) => const Divider(height: 1, indent: 76),
                          itemBuilder: (context, i) {
                            final c = chats[i];
                            return ListTile(
                              key: Key('conversation-${c.otherId}'),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                              leading: CircleAvatar(
                                radius: 26,
                                backgroundColor: theme.colorScheme.tertiary,
                                foregroundColor: theme.colorScheme.onTertiary,
                                child: Text(c.displayName.isEmpty ? '?' : c.displayName.characters.first.toUpperCase()),
                              ),
                              title: Text(c.displayName, style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text(_preview(c, me), maxLines: 1, overflow: TextOverflow.ellipsis),
                              onTap: () => _open(context, ref, c),
                            );
                          },
                        ),
                ),
          ),
        ],
      ),
    );
  }

  String _preview(Conversation c, String? me) {
    final body = c.lastBody;
    if (body == null) return 'Say hi to ${c.displayName}';
    return c.lastSenderId == me ? 'You: $body' : body;
  }
}
