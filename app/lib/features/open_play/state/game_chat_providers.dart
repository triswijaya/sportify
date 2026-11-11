import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/state/auth_providers.dart';
import '../../chat/data/chat_outbox.dart';
import '../../chat/state/chat_providers.dart';
import '../../push/data/push_notifier.dart';
import '../data/game_chat_repository.dart';
import '../data/game_message.dart';

/// Sends game messages and keeps them safe until the server has them: the same outbox as one-to-one
/// chat, writing to the same on-device store, so a message written offline survives closing the app.
final gameChatOutboxProvider = Provider<Outbox<GameMessage>>((ref) {
  final outbox = Outbox<GameMessage>(
    send: ref.watch(gameChatRepositoryProvider).send,
    store: ref.watch(chatStoreProvider),
    ownerId: () => ref.read(currentUserIdProvider),
    prefix: gameOutboxPrefix,
  );
  ref.onDispose(outbox.dispose);

  // A message the server has stored is announced to the others, also when it was queued for a while.
  // Not waited for: it never delays or fails a send, and the function pushes each message once.
  final announce = outbox.events.listen((event) {
    if (event case OutboxSent(:final message)) {
      unawaited(ref.read(pushNotifierProvider).notify(PushKind.gameMessage, message.id));
    }
  });
  ref.onDispose(announce.cancel);
  return outbox;
});
