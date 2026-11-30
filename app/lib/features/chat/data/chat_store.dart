import '../../open_play/data/game_message.dart';
import 'chat_models.dart';

/// `queued` is waiting for the network; `failed` was refused by the server and will not be retried.
enum OutboxStatus { queued, failed }

/// A message written on this device that the server has not confirmed yet.
class OutboxEntry {
  const OutboxEntry({
    required this.clientId,
    required this.otherId,
    required this.body,
    required this.createdAt,
    this.status = OutboxStatus.queued,
    this.failure,
    this.attempts = 0,
  });

  final String clientId;
  final String otherId;
  final String body;
  final DateTime createdAt;
  final OutboxStatus status;

  /// Why it was refused, for the person to read. Set when [status] is failed.
  final String? failure;

  /// How many times sending was tried and did not get an answer.
  final int attempts;

  OutboxEntry copyWith({OutboxStatus? status, String? failure, int? attempts}) => OutboxEntry(
    clientId: clientId,
    otherId: otherId,
    body: body,
    createdAt: createdAt,
    status: status ?? this.status,
    failure: failure ?? this.failure,
    attempts: attempts ?? this.attempts,
  );
}

/// What is kept on the device: the messages written but not yet confirmed (the outbox),
/// and a copy of what the server sent, so a conversation opens at once and reads offline.
///
/// Everything is kept per user (`ownerId`), so another account on the same device never
/// sees or sends someone else's data.
abstract interface class ChatStore {
  /// The most messages kept per conversation; older ones are dropped.
  static const messageLimit = 200;

  /// Saves or updates messages of one conversation. A message is the same message when
  /// sender and client id match.
  Future<void> cacheMessages(String ownerId, String otherId, List<Message> messages);

  /// The saved messages of one conversation, oldest first.
  Future<List<Message>> cachedMessages(String ownerId, String otherId);

  /// Saves or updates messages of one game's chat, with their senders' names. Like direct chats, only
  /// the latest [messageLimit] are kept.
  Future<void> cacheGameMessages(String ownerId, String gameId, List<GameMessage> messages);

  /// The saved messages of one game's chat, oldest first.
  Future<List<GameMessage>> cachedGameMessages(String ownerId, String gameId);

  /// Replaces the saved chat list.
  Future<void> cacheConversations(String ownerId, List<Conversation> conversations);

  /// The saved chat list, in the order it was saved.
  Future<List<Conversation>> cachedConversations(String ownerId);

  /// Adds a message to the outbox. If the client id is already there, nothing changes.
  Future<void> enqueue(String ownerId, OutboxEntry entry);

  /// The outbox, oldest first: the order the messages were written in.
  Future<List<OutboxEntry>> outbox(String ownerId, {String? otherId});

  Future<void> removeFromOutbox(String ownerId, String clientId);

  /// Records one more try that got no answer.
  Future<void> markAttempt(String ownerId, String clientId);

  Future<void> markOutboxFailed(String ownerId, String clientId, String reason);

  /// Forgets everything kept for this user (when they sign out).
  Future<void> clearOwner(String ownerId);
}

/// Keeps everything in memory, so it is lost when the app closes. Used in tests and on
/// the web, where the database needs extra files; phones use the SQLite store.
class MemoryChatStore implements ChatStore {
  final _messages = <String, Map<(String, String), Message>>{}; // by "owner|other"
  final _gameMessages = <String, Map<(String, String), GameMessage>>{}; // by "owner|game"
  final _conversations = <String, List<Conversation>>{};
  final _outbox = <(String, OutboxEntry)>[];

  String _key(String owner, String other) => '$owner|$other';

  @override
  Future<void> cacheMessages(String ownerId, String otherId, List<Message> messages) async {
    final saved = _messages.putIfAbsent(_key(ownerId, otherId), () => {});
    for (final m in messages) {
      saved[(m.senderId, m.clientId)] = m;
    }
    if (saved.length > ChatStore.messageLimit) {
      final newest = saved.values.toList()..sort((a, b) => b.seq.compareTo(a.seq));
      final keep = newest.take(ChatStore.messageLimit).map((m) => (m.senderId, m.clientId)).toSet();
      saved.removeWhere((key, _) => !keep.contains(key));
    }
  }

  @override
  Future<List<Message>> cachedMessages(String ownerId, String otherId) async =>
      (_messages[_key(ownerId, otherId)]?.values.toList() ?? [])..sort((a, b) => a.seq.compareTo(b.seq));

  @override
  Future<void> cacheGameMessages(String ownerId, String gameId, List<GameMessage> messages) async {
    final saved = _gameMessages.putIfAbsent(_key(ownerId, gameId), () => {});
    for (final m in messages) {
      saved[(m.senderId, m.clientId)] = m;
    }
    if (saved.length > ChatStore.messageLimit) {
      final newest = saved.values.toList()..sort((a, b) => b.seq.compareTo(a.seq));
      final keep = newest.take(ChatStore.messageLimit).map((m) => (m.senderId, m.clientId)).toSet();
      saved.removeWhere((key, _) => !keep.contains(key));
    }
  }

  @override
  Future<List<GameMessage>> cachedGameMessages(String ownerId, String gameId) async =>
      (_gameMessages[_key(ownerId, gameId)]?.values.toList() ?? [])..sort((a, b) => a.seq.compareTo(b.seq));

  @override
  Future<void> cacheConversations(String ownerId, List<Conversation> conversations) async =>
      _conversations[ownerId] = List.of(conversations);

  @override
  Future<List<Conversation>> cachedConversations(String ownerId) async => List.of(_conversations[ownerId] ?? []);

  @override
  Future<void> enqueue(String ownerId, OutboxEntry entry) async {
    if (_outbox.any((e) => e.$1 == ownerId && e.$2.clientId == entry.clientId)) return;
    _outbox.add((ownerId, entry));
  }

  @override
  Future<List<OutboxEntry>> outbox(String ownerId, {String? otherId}) async => [
    for (final (owner, entry) in _outbox)
      if (owner == ownerId && (otherId == null || entry.otherId == otherId)) entry,
  ];

  void _change(String ownerId, String clientId, OutboxEntry Function(OutboxEntry) change) {
    for (var i = 0; i < _outbox.length; i++) {
      final (owner, entry) = _outbox[i];
      if (owner == ownerId && entry.clientId == clientId) _outbox[i] = (owner, change(entry));
    }
  }

  @override
  Future<void> removeFromOutbox(String ownerId, String clientId) async =>
      _outbox.removeWhere((e) => e.$1 == ownerId && e.$2.clientId == clientId);

  @override
  Future<void> markAttempt(String ownerId, String clientId) async =>
      _change(ownerId, clientId, (e) => e.copyWith(attempts: e.attempts + 1));

  @override
  Future<void> markOutboxFailed(String ownerId, String clientId, String reason) async =>
      _change(ownerId, clientId, (e) => e.copyWith(status: OutboxStatus.failed, failure: reason));

  @override
  Future<void> clearOwner(String ownerId) async {
    _messages.removeWhere((key, _) => key.startsWith('$ownerId|'));
    _gameMessages.removeWhere((key, _) => key.startsWith('$ownerId|'));
    _conversations.remove(ownerId);
    _outbox.removeWhere((e) => e.$1 == ownerId);
  }
}
