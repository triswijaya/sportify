import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/state/auth_providers.dart';
import '../data/chat_models.dart';
import '../data/chat_outbox.dart';
import '../data/chat_repository.dart';
import '../data/chat_store.dart';
import 'chat_providers.dart';

/// A random version 4 UUID, made on the device for each message. The server stores
/// one message per (sender, client id), so sending the same one again is harmless.
String newClientId() {
  final random = Random.secure();
  final b = List<int>.generate(16, (_) => random.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String hex(int from, int to) => b.sublist(from, to).map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}

/// Overridden in tests to get predictable ids.
final clientIdGeneratorProvider = Provider<String Function()>((ref) => newClientId);

/// `sending` is being sent right now; `queued` could not reach the server and waits for
/// the connection (it is kept on the device and sent by itself); `failed` was refused by
/// the server and will not be sent.
enum SendStatus { sent, sending, queued, failed }

/// A message as shown: either stored on the server (`sent`) or still local.
class ChatMessage {
  const ChatMessage({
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
  final SendStatus status;

  /// Null until the server has stored it.
  final String? id;
  final int? seq;

  /// Why a failed message was refused, for the person to read.
  final String? failure;

  ChatMessage copyWith({SendStatus? status, String? failure}) => ChatMessage(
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

class ChatState {
  const ChatState({
    this.messages = const [],
    this.loading = true,
    this.error,
    this.offline = false,
    this.hasOlder = false,
    this.loadingOlder = false,
    this.olderFailed = false,
  });

  /// Oldest first: what the server stored in `seq` order, then what is still being sent.
  final List<ChatMessage> messages;
  final bool loading;

  /// Set when there is nothing to show and the conversation could not be loaded.
  final String? error;

  /// The server could not be reached, so what is shown is what was saved on this device.
  final bool offline;

  /// The server may have messages before the oldest one shown.
  final bool hasOlder;
  final bool loadingOlder;

  /// The last attempt to load older messages failed; another tap tries again.
  final bool olderFailed;

  ChatState copyWith({
    List<ChatMessage>? messages,
    bool? loading,
    Object? error = _keep,
    bool? offline,
    bool? hasOlder,
    bool? loadingOlder,
    bool? olderFailed,
  }) => ChatState(
    messages: messages ?? this.messages,
    loading: loading ?? this.loading,
    error: identical(error, _keep) ? this.error : error as String?,
    offline: offline ?? this.offline,
    hasOlder: hasOlder ?? this.hasOlder,
    loadingOlder: loadingOlder ?? this.loadingOlder,
    olderFailed: olderFailed ?? this.olderFailed,
  );
}

const _keep = Object();

/// One conversation: what was saved on the device, then what the server has, new
/// messages as they arrive, and sending through the outbox.
class ChatController extends Notifier<ChatState> {
  ChatController(this.otherId);

  final String otherId;

  late final String _me = ref.read(currentUserIdProvider) ?? '';
  StreamSubscription<Message>? _live;
  StreamSubscription<OutboxEvent>? _outboxEvents;
  var _connectedBefore = false;

  ChatRepository get _repo => ref.read(chatRepositoryProvider);
  ChatStore get _store => ref.read(chatStoreProvider);
  ChatOutbox get _outbox => ref.read(chatOutboxProvider);

  @override
  ChatState build() {
    // Listen before loading, so a message that arrives during the load is not missed.
    _live = _repo.incoming(otherId, onSubscribed: _onSubscribed).listen(_onLive);
    _outboxEvents = _outbox.events.listen(_onOutbox);
    ref.onDispose(() {
      _live?.cancel();
      _outboxEvents?.cancel();
    });
    Future.microtask(_load);
    return const ChatState();
  }

  Future<void> reload() {
    state = state.copyWith(loading: state.messages.isEmpty, error: null);
    return _fetch();
  }

  Future<void> _load() async {
    // What is on the device shows first, so the conversation opens at once and can be read offline.
    final saved = await _store.cachedMessages(_me, otherId);
    final waiting = await _store.outbox(_me, otherId: otherId);
    if (!ref.mounted) return;
    var messages = state.messages;
    for (final m in saved) {
      messages = _merge(messages, _stored(m));
    }
    for (final e in waiting) {
      messages = _merge(messages, _fromOutbox(e));
    }
    state = state.copyWith(messages: messages, loading: messages.isEmpty);
    await _fetch();
  }

  Future<void> _fetch() async {
    try {
      final history = await _repo.fetchMessages(otherId);
      if (!ref.mounted) return;
      var messages = state.messages;
      for (final m in history) {
        messages = _merge(messages, _stored(m));
      }
      state = state.copyWith(
        messages: messages,
        loading: false,
        error: null,
        offline: false,
        // A later refetch of the latest page says nothing about pages already scrolled back to.
        hasOlder: _scrolledBack ? null : history.length == ChatRepository.pageSize,
      );
      await _store.cacheMessages(_me, otherId, history);
    } catch (_) {
      if (!ref.mounted) return;
      // With something saved to show, the person can still read; otherwise it is an error.
      state = state.messages.isNotEmpty
          ? state.copyWith(loading: false, offline: true)
          : state.copyWith(loading: false, error: 'Could not load the conversation.');
    }
  }

  var _scrolledBack = false;

  /// Loads the page of messages before the oldest one shown. Only kept in memory: the device saves
  /// the latest page, so the saved copy stays small however far back someone scrolls.
  Future<void> loadOlder() async {
    if (!state.hasOlder || state.loadingOlder) return;
    final oldest = state.messages.where((m) => m.seq != null).firstOrNull?.seq;
    if (oldest == null) return;
    state = state.copyWith(loadingOlder: true, olderFailed: false);
    try {
      final page = await _repo.fetchMessages(otherId, beforeSeq: oldest);
      if (!ref.mounted) return;
      _scrolledBack = true;
      var messages = state.messages;
      for (final m in page) {
        messages = _merge(messages, _stored(m));
      }
      state = state.copyWith(
        messages: messages,
        loadingOlder: false,
        hasOlder: page.length == ChatRepository.pageSize,
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(loadingOlder: false, olderFailed: true);
    }
  }

  /// The live connection was established. Messages sent while it was down are not replayed,
  /// so a reconnection fetches what was missed, and tries anything waiting to be sent. The
  /// first connection needs neither: the history is loaded anyway.
  void _onSubscribed() {
    if (_connectedBefore) {
      _outbox.kick();
      unawaited(_fetch());
    }
    _connectedBefore = true;
  }

  void _onLive(Message m) {
    state = state.copyWith(messages: _merge(state.messages, _stored(m)));
    unawaited(_store.cacheMessages(_me, otherId, [m]));
  }

  void _onOutbox(OutboxEvent event) {
    // The outbox serves every conversation; only react to this conversation's messages.
    if (!state.messages.any((m) => m.mine && m.clientId == event.clientId)) return;
    switch (event) {
      case OutboxSent(:final message):
        state = state.copyWith(messages: _merge(state.messages, _stored(message)));
        unawaited(_store.cacheMessages(_me, otherId, [message]));
      case OutboxDeferred():
        _update(event.clientId, (m) => m.status == SendStatus.sent ? m : m.copyWith(status: SendStatus.queued));
      case OutboxRefused(:final reason):
        _update(event.clientId, (m) => m.copyWith(status: SendStatus.failed, failure: reason));
    }
  }

  ChatMessage _stored(Message m) => ChatMessage(
    clientId: m.clientId,
    id: m.id,
    seq: m.seq,
    senderId: m.senderId,
    body: m.body,
    createdAt: m.createdAt,
    mine: m.senderId == _me,
    status: SendStatus.sent,
  );

  ChatMessage _fromOutbox(OutboxEntry e) => ChatMessage(
    clientId: e.clientId,
    senderId: _me,
    body: e.body,
    createdAt: e.createdAt,
    mine: true,
    status: e.status == OutboxStatus.failed ? SendStatus.failed : SendStatus.queued,
    failure: e.failure,
  );

  /// Adds [incoming], or replaces the copy that is already there: a message is the
  /// same message when sender and client id match, whether it came from the saved copy,
  /// the history, the live stream (including the echo of my own send) or the outbox.
  List<ChatMessage> _merge(List<ChatMessage> list, ChatMessage incoming) {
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

  void _update(String clientId, ChatMessage Function(ChatMessage) change) {
    state = state.copyWith(
      messages: [for (final m in state.messages) m.clientId == clientId && m.mine ? change(m) : m],
    );
  }

  /// Shows the message at once and hands it to the outbox, which saves it on the device
  /// and sends it, again and again if need be, until the server has it.
  Future<void> send(String text) async {
    final body = text.trim();
    if (body.isEmpty) return;
    final clientId = ref.read(clientIdGeneratorProvider)();
    final createdAt = DateTime.now().toUtc();
    state = state.copyWith(
      messages: _merge(
        state.messages,
        ChatMessage(
          clientId: clientId,
          senderId: _me,
          body: body,
          createdAt: createdAt,
          mine: true,
          status: SendStatus.sending,
        ),
      ),
    );
    await _outbox.send(otherId, body, clientId, createdAt);
  }

  /// Removes a message the server refused. A message still waiting to be sent stays.
  Future<void> discard(String clientId) async {
    final message = state.messages.where((m) => m.mine && m.clientId == clientId).firstOrNull;
    if (message == null || message.status != SendStatus.failed) return;
    state = state.copyWith(
      messages: [
        for (final m in state.messages)
          if (m != message) m,
      ],
    );
    await _store.removeFromOutbox(_me, clientId);
  }
}

final chatControllerProvider = NotifierProvider.autoDispose.family<ChatController, ChatState, String>(
  ChatController.new,
);

/// The chat list: the caller's matches, most recent activity first. Without a connection
/// it shows the list as last seen.
final conversationsProvider = FutureProvider.autoDispose<List<Conversation>>(
  (ref) async {
    final store = ref.watch(chatStoreProvider);
    final me = ref.watch(currentUserIdProvider);
    try {
      final list = await ref.watch(chatRepositoryProvider).fetchConversations();
      if (me != null) await store.cacheConversations(me, list);
      return list;
    } catch (_) {
      final saved = me == null ? <Conversation>[] : await store.cachedConversations(me);
      if (saved.isNotEmpty) return saved;
      rethrow;
    }
  },
  retry: (_, _) => null, // the screen has its own "Try again"
);
