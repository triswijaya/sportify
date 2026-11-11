import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/state/auth_providers.dart';
import '../../chat/state/chat_controller.dart' show clientIdGeneratorProvider;
import '../../push/data/push_notifier.dart';
import '../data/game_chat_repository.dart';
import '../data/game_message.dart';

/// `sending` is on its way; `failed` did not reach the server, and [GameChatMessage.retryable]
/// says whether sending it again could work.
enum GameSendStatus { sent, sending, failed }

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
    this.retryable = true,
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

  /// Why a failed message did not go, for the person to read.
  final String? failure;
  final bool retryable;

  GameChatMessage failed(GameChatFailure f) => GameChatMessage(
    clientId: clientId,
    senderId: senderId,
    body: body,
    createdAt: createdAt,
    mine: mine,
    status: GameSendStatus.failed,
    failure: f.message,
    retryable: f.retryable,
  );

  GameChatMessage sending() => GameChatMessage(
    clientId: clientId,
    senderId: senderId,
    body: body,
    createdAt: createdAt,
    mine: mine,
    status: GameSendStatus.sending,
  );
}

class GameChatState {
  const GameChatState({this.messages = const [], this.names = const {}, this.loading = true, this.error});

  /// Oldest first: what the server stored in `seq` order, then what is still local.
  final List<GameChatMessage> messages;

  /// Display names by user id, from the history and from lookups.
  final Map<String, String> names;
  final bool loading;

  /// Set when there is nothing to show and the chat could not be loaded.
  final String? error;

  String nameOf(String userId) => names[userId] ?? 'Someone';

  GameChatState copyWith({
    List<GameChatMessage>? messages,
    Map<String, String>? names,
    bool? loading,
    Object? error = _keep,
  }) => GameChatState(
    messages: messages ?? this.messages,
    names: names ?? this.names,
    loading: loading ?? this.loading,
    error: identical(error, _keep) ? this.error : error as String?,
  );
}

const _keep = Object();

/// One game's chat: the history, new messages as they arrive, and sending.
///
/// shortcut: a message that does not reach the server stays on screen with Retry, but is not
/// kept on the device, so closing the app loses it. The 1:1 chat has an outbox for that.
class GameChatController extends Notifier<GameChatState> {
  GameChatController(this.gameId);

  final String gameId;

  late final String _me = ref.read(currentUserIdProvider) ?? '';
  StreamSubscription<GameMessage>? _live;
  var _connectedBefore = false;
  final _asked = <String>{};

  GameChatRepository get _repo => ref.read(gameChatRepositoryProvider);

  @override
  GameChatState build() {
    // Listen before loading, so a message that arrives during the load is not missed.
    _live = _repo.incoming(gameId, onSubscribed: _onSubscribed).listen(_onLive);
    ref.onDispose(() => _live?.cancel());
    Future.microtask(_fetch);
    return const GameChatState();
  }

  Future<void> reload() {
    state = state.copyWith(loading: state.messages.isEmpty, error: null);
    return _fetch();
  }

  Future<void> _fetch() async {
    try {
      final history = await _repo.fetchMessages(gameId);
      if (!ref.mounted) return;
      var messages = state.messages;
      final names = {...state.names};
      for (final m in history) {
        messages = _merge(messages, _stored(m));
        if (m.senderName != null) names[m.senderId] = m.senderName!;
      }
      state = state.copyWith(messages: messages, names: names, loading: false, error: null);
    } catch (_) {
      if (!ref.mounted) return;
      state = state.messages.isNotEmpty
          ? state.copyWith(loading: false)
          : state.copyWith(loading: false, error: 'Could not load the chat.');
    }
  }

  /// The live connection was established. Messages sent while it was down are not replayed, so a
  /// reconnection fetches what was missed. The first connection needs nothing: history is loaded anyway.
  void _onSubscribed() {
    if (_connectedBefore) unawaited(_fetch());
    _connectedBefore = true;
  }

  void _onLive(GameMessage m) {
    state = state.copyWith(messages: _merge(state.messages, _stored(m)));
    if (m.senderName != null) {
      state = state.copyWith(names: {...state.names, m.senderId: m.senderName!});
    } else if (m.senderId != _me) {
      unawaited(_learnName(m.senderId));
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

  /// Adds [incoming], or replaces the copy that is already there: a message is the same message
  /// when sender and client id match, whether it came from the history, the live stream
  /// (including the echo of my own send) or the answer to a send.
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

  void _replace(String clientId, GameChatMessage Function(GameChatMessage) change) {
    state = state.copyWith(
      messages: [for (final m in state.messages) m.clientId == clientId && m.mine ? change(m) : m],
    );
  }

  /// Shows the message at once and sends it. If that fails it stays, marked as not sent.
  Future<void> send(String text) async {
    final body = text.trim();
    if (body.isEmpty) return;
    final clientId = ref.read(clientIdGeneratorProvider)();
    state = state.copyWith(
      messages: _merge(
        state.messages,
        GameChatMessage(
          clientId: clientId,
          senderId: _me,
          body: body,
          createdAt: DateTime.now().toUtc(),
          mine: true,
          status: GameSendStatus.sending,
        ),
      ),
    );
    await _deliver(clientId, body);
  }

  /// Sends a failed message again with the same client id, so it is stored once even if the
  /// first try did get through. A message the server refused is not sent again.
  Future<void> retry(String clientId) async {
    final message = state.messages.where((m) => m.mine && m.clientId == clientId).firstOrNull;
    if (message == null || message.status != GameSendStatus.failed || !message.retryable) return;
    _replace(clientId, (m) => m.sending());
    await _deliver(clientId, message.body);
  }

  Future<void> _deliver(String clientId, String body) async {
    try {
      final stored = await _repo.send(gameId, body, clientId);
      if (!ref.mounted) return;
      state = state.copyWith(messages: _merge(state.messages, _stored(stored)));
      // The message is safe on the server; now tell the others. Not waited for: it never delays or fails a send.
      unawaited(ref.read(pushNotifierProvider).notify(PushKind.gameMessage, stored.id));
    } on GameChatFailure catch (failure) {
      if (ref.mounted) _replace(clientId, (m) => m.failed(failure));
    } catch (_) {
      if (ref.mounted) {
        _replace(
          clientId,
          (m) => m.failed(const GameChatFailure(GameChatFailureKind.unknown, 'Not sent. Check your connection.')),
        );
      }
    }
  }

  /// Removes a message that did not go.
  void discard(String clientId) {
    state = state.copyWith(
      messages: [
        for (final m in state.messages)
          if (!(m.mine && m.clientId == clientId && m.status == GameSendStatus.failed)) m,
      ],
    );
  }
}

/// Auto-disposed, so closing the chat closes its live connection.
final gameChatControllerProvider = NotifierProvider.autoDispose.family<GameChatController, GameChatState, String>(
  GameChatController.new,
);
