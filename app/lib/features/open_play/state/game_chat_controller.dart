import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/state/auth_providers.dart';
import '../../chat/data/chat_outbox.dart';
import '../../chat/data/chat_store.dart';
import '../../chat/state/chat_controller.dart' show clientIdGeneratorProvider;
import '../../chat/state/chat_providers.dart';
import '../data/game_chat_repository.dart';
import '../data/game_message.dart';
import 'game_chat_providers.dart';

/// `sending` is on its way; `queued` could not reach the server and waits for the connection (it is
/// kept on the device and sent by itself); `failed` was refused by the server and will not be sent.
enum GameSendStatus { sent, sending, queued, failed }

/// A message as shown: stored on the server (`sent`) or still local.
class GameChatMessage {
  const GameChatMessage({
    required this.clientId,
    required this.senderId,
    required this.body,
    required this.createdAt,
    required this.mine,
    required this.status,
    this.id,
    this.seq,
    this.failure,
  });

  final String clientId;
  final String senderId;
  final String body;
  final DateTime createdAt;
  final bool mine;
  final GameSendStatus status;

  /// Null until the server has stored it.
  final String? id;
  final int? seq;

  /// Why a failed message was refused, for the person to read.
  final String? failure;

  GameChatMessage copyWith({GameSendStatus? status, String? failure}) => GameChatMessage(
    clientId: clientId,
    senderId: senderId,
    body: body,
    createdAt: createdAt,
    mine: mine,
    id: id,
    seq: seq,
    status: status ?? this.status,
    failure: failure ?? this.failure,
  );
}

class GameChatState {
  const GameChatState({
    this.messages = const [],
    this.names = const {},
    this.loading = true,
    this.error,
    this.offline = false,
    this.hasOlder = false,
    this.loadingOlder = false,
    this.olderFailed = false,
  });

  /// Oldest first: what the server stored in `seq` order, then what is still local.
  final List<GameChatMessage> messages;

  /// Display names by user id, from the history and from lookups.
  final Map<String, String> names;
  final bool loading;

  /// Set when there is nothing to show and the chat could not be loaded.
  final String? error;

  /// The server could not be reached, so what is shown is what was saved on this device.
  final bool offline;

  /// The server may have messages before the oldest one shown.
  final bool hasOlder;
  final bool loadingOlder;

  /// The last attempt to load older messages failed; another tap tries again.
  final bool olderFailed;

  String nameOf(String userId) => names[userId] ?? 'Someone';

  GameChatState copyWith({
    List<GameChatMessage>? messages,
    Map<String, String>? names,
    bool? loading,
    Object? error = _keep,
    bool? offline,
    bool? hasOlder,
    bool? loadingOlder,
    bool? olderFailed,
  }) => GameChatState(
    messages: messages ?? this.messages,
    names: names ?? this.names,
    loading: loading ?? this.loading,
    error: identical(error, _keep) ? this.error : error as String?,
    offline: offline ?? this.offline,
    hasOlder: hasOlder ?? this.hasOlder,
    loadingOlder: loadingOlder ?? this.loadingOlder,
    olderFailed: olderFailed ?? this.olderFailed,
  );
}

const _keep = Object();

/// One game's chat: what was saved on the device, then what the server has, new messages as they
/// arrive, and sending through the outbox.
class GameChatController extends Notifier<GameChatState> {
  GameChatController(this.gameId);

  final String gameId;

  late final String _me = ref.read(currentUserIdProvider) ?? '';
  StreamSubscription<GameMessage>? _live;
  StreamSubscription<OutboxEvent<GameMessage>>? _outboxEvents;
  var _connectedBefore = false;
  final _asked = <String>{};

  GameChatRepository get _repo => ref.read(gameChatRepositoryProvider);
  ChatStore get _store => ref.read(chatStoreProvider);
  Outbox<GameMessage> get _outbox => ref.read(gameChatOutboxProvider);

  @override
  GameChatState build() {
    // Listen before loading, so a message that arrives during the load is not missed.
    _live = _repo.incoming(gameId, onSubscribed: _onSubscribed).listen(_onLive);
    _outboxEvents = _outbox.events.listen(_onOutbox);
    ref.onDispose(() {
      _live?.cancel();
      _outboxEvents?.cancel();
    });
    Future.microtask(_load);
    return const GameChatState();
  }

  Future<void> reload() {
    state = state.copyWith(loading: state.messages.isEmpty, error: null);
    return _fetch();
  }

  Future<void> _load() async {
    // What is on the device shows first, so the chat opens at once and can be read offline: the saved
    // copy of what the server sent, and what was written here and not confirmed (also after a restart).
    final saved = await _store.cachedGameMessages(_me, gameId);
    final waiting = await _store.outbox(_me, otherId: _outbox.keyFor(gameId));
    if (!ref.mounted) return;
    _addStored(saved);
    var messages = state.messages;
    for (final e in waiting) {
      messages = _merge(messages, _fromOutbox(e));
    }
    state = state.copyWith(messages: messages, loading: messages.isEmpty);
    await _fetch();
  }

  Future<void> _fetch() async {
    try {
      final history = await _repo.fetchMessages(gameId);
      if (!ref.mounted) return;
      _addStored(history);
      state = state.copyWith(
        loading: false,
        error: null,
        offline: false,
        // A later refetch of the latest page says nothing about pages already scrolled back to.
        hasOlder: _scrolledBack ? null : history.length == GameChatRepository.pageSize,
      );
      await _store.cacheGameMessages(_me, gameId, history);
    } catch (_) {
      if (!ref.mounted) return;
      // With something saved to show, the person can still read; otherwise it is an error.
      state = state.messages.isNotEmpty
          ? state.copyWith(loading: false, offline: true)
          : state.copyWith(loading: false, error: 'Could not load the chat.');
    }
  }

  void _addStored(List<GameMessage> page) {
    var messages = state.messages;
    final names = {...state.names};
    for (final m in page) {
      messages = _merge(messages, _stored(m));
      if (m.senderName != null) names[m.senderId] = m.senderName!;
    }
    state = state.copyWith(messages: messages, names: names);
  }

  var _scrolledBack = false;

  /// Loads the page of messages before the oldest one shown.
  Future<void> loadOlder() async {
    if (!state.hasOlder || state.loadingOlder) return;
    final oldest = state.messages.where((m) => m.seq != null).firstOrNull?.seq;
    if (oldest == null) return;
    state = state.copyWith(loadingOlder: true, olderFailed: false);
    try {
      final page = await _repo.fetchMessages(gameId, beforeSeq: oldest);
      if (!ref.mounted) return;
      _scrolledBack = true;
      _addStored(page);
      state = state.copyWith(loadingOlder: false, hasOlder: page.length == GameChatRepository.pageSize);
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(loadingOlder: false, olderFailed: true);
    }
  }

  /// The live connection was established. Messages sent while it was down are not replayed, so a
  /// reconnection fetches what was missed and tries what is waiting to go out. The first connection
  /// needs neither: history is loaded anyway.
  void _onSubscribed() {
    if (_connectedBefore) {
      _outbox.kick();
      unawaited(_fetch());
    }
    _connectedBefore = true;
  }

  void _onLive(GameMessage m) {
    state = state.copyWith(messages: _merge(state.messages, _stored(m)));
    unawaited(_store.cacheGameMessages(_me, gameId, [m]));
    if (m.senderName != null) {
      state = state.copyWith(names: {...state.names, m.senderId: m.senderName!});
    } else if (m.senderId != _me) {
      unawaited(_learnName(m.senderId));
    }
  }

  void _onOutbox(OutboxEvent<GameMessage> event) {
    // The outbox serves every game; only react to this chat's messages.
    if (!state.messages.any((m) => m.mine && m.clientId == event.clientId)) return;
    switch (event) {
      case OutboxSent(:final message):
        state = state.copyWith(messages: _merge(state.messages, _stored(message)));
        unawaited(_store.cacheGameMessages(_me, gameId, [message]));
      case OutboxDeferred():
        _update(event.clientId, (m) => m.status == GameSendStatus.sent ? m : m.copyWith(status: GameSendStatus.queued));
      case OutboxRefused(:final reason):
        _update(event.clientId, (m) => m.copyWith(status: GameSendStatus.failed, failure: reason));
    }
  }

  /// A live message has no profile with it, so ask once for the sender's name.
  Future<void> _learnName(String userId) async {
    if (state.names.containsKey(userId) || !_asked.add(userId)) return;
    try {
      final name = await _repo.fetchDisplayName(userId);
      if (ref.mounted && name != null) state = state.copyWith(names: {...state.names, userId: name});
    } catch (_) {
      _asked.remove(userId); // try again with the next message from them
    }
  }

  GameChatMessage _stored(GameMessage m) => GameChatMessage(
    clientId: m.clientId,
    id: m.id,
    seq: m.seq,
    senderId: m.senderId,
    body: m.body,
    createdAt: m.createdAt,
    mine: m.senderId == _me,
    status: GameSendStatus.sent,
  );

  GameChatMessage _fromOutbox(OutboxEntry e) => GameChatMessage(
    clientId: e.clientId,
    senderId: _me,
    body: e.body,
    createdAt: e.createdAt,
    mine: true,
    status: e.status == OutboxStatus.failed ? GameSendStatus.failed : GameSendStatus.queued,
    failure: e.failure,
  );

  /// Adds [incoming], or replaces the copy that is already there: a message is the same message
  /// when sender and client id match, whether it came from the history, the live stream
  /// (including the echo of my own send), the outbox or the answer to a send.
  List<GameChatMessage> _merge(List<GameChatMessage> list, GameChatMessage incoming) {
    final others = [
      for (final m in list)
        if (!(m.senderId == incoming.senderId && m.clientId == incoming.clientId)) m,
    ];
    final stored = [...others.where((m) => m.seq != null), if (incoming.seq != null) incoming]
      ..sort((a, b) => a.seq!.compareTo(b.seq!));
    // Messages not yet stored keep the order they were written in, after the stored ones.
    final local = [...others.where((m) => m.seq == null), if (incoming.seq == null) incoming];
    return [...stored, ...local];
  }

  void _update(String clientId, GameChatMessage Function(GameChatMessage) change) {
    state = state.copyWith(
      messages: [for (final m in state.messages) m.clientId == clientId && m.mine ? change(m) : m],
    );
  }

  /// Shows the message at once and hands it to the outbox, which saves it on the device and sends it,
  /// again and again if need be, until the server has it.
  Future<void> send(String text) async {
    final body = text.trim();
    if (body.isEmpty) return;
    final clientId = ref.read(clientIdGeneratorProvider)();
    final createdAt = DateTime.now().toUtc();
    state = state.copyWith(
      messages: _merge(
        state.messages,
        GameChatMessage(
          clientId: clientId,
          senderId: _me,
          body: body,
          createdAt: createdAt,
          mine: true,
          status: GameSendStatus.sending,
        ),
      ),
    );
    await _outbox.send(gameId, body, clientId, createdAt);
  }

  /// Removes a message the server refused. A message still waiting to be sent stays.
  Future<void> discard(String clientId) async {
    final message = state.messages.where((m) => m.mine && m.clientId == clientId).firstOrNull;
    if (message == null || message.status != GameSendStatus.failed) return;
    state = state.copyWith(
      messages: [
        for (final m in state.messages)
          if (m != message) m,
      ],
    );
    await _store.removeFromOutbox(_me, clientId);
  }
}

/// Auto-disposed, so closing the chat closes its live connection.
final gameChatControllerProvider = NotifierProvider.autoDispose.family<GameChatController, GameChatState, String>(
  GameChatController.new,
);
