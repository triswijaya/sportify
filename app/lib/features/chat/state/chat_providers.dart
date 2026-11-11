import 'dart:async';

import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/local/app_database.dart';
import '../../auth/state/auth_providers.dart';
import '../../push/data/push_notifier.dart';
import '../data/chat_outbox.dart';
import '../data/chat_repository.dart';
import '../data/chat_store.dart';
import '../data/drift_chat_store.dart';

// shortcut: on the web the store lives in memory and is lost on reload; phones use SQLite. The
// web database needs extra files (a WebAssembly build of SQLite and a worker) that this project
// does not ship, because the web is only a development view.
/// What is kept on this device: the outbox and a copy of what the server sent.
final chatStoreProvider = Provider<ChatStore>((ref) {
  if (kIsWeb) return MemoryChatStore();
  final database = AppDatabase(driftDatabase(name: 'sportify'));
  ref.onDispose(database.close);
  return DriftChatStore(database);
});

/// Sends messages and keeps them safe until the server has them.
final chatOutboxProvider = Provider<ChatOutbox>((ref) {
  final store = ref.watch(chatStoreProvider);
  final outbox = ChatOutbox(
    repo: ref.watch(chatRepositoryProvider),
    store: store,
    ownerId: () => ref.read(currentUserIdProvider),
  );
  ref.onDispose(outbox.dispose);

  // A message the server has stored is announced to the other person. Not waited for: it never
  // delays or fails a send, and the function pushes each message once however often it is asked.
  final announce = outbox.events.listen((event) {
    if (event case OutboxSent(:final message)) {
      unawaited(ref.read(pushNotifierProvider).notify(PushKind.directMessage, message.id));
    }
  });
  ref.onDispose(announce.cancel);

  // When someone signs out, forget what was kept for them on this device: their saved
  // messages must not be there for the next person who signs in. Messages they had
  // written but not yet sent are lost with it.
  ref.listen(currentUserIdProvider, (previous, next) {
    if (previous != null && previous != next) unawaited(store.clearOwner(previous));
  });
  return outbox;
});
