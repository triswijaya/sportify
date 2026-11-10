import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/state/auth_providers.dart';
import '../data/chat_models.dart';
import '../data/chat_repository.dart';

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

enum SendStatus { sent, sending, failed }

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
    this.retryable = true,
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

  /// Why a failed message was not sent, for the person to read.
  final String? failure;

  /// Whether trying again could work.
  final bool retryable;

  ChatMessage copyWith({SendStatus? status, String? failure, bool? retryable}) => ChatMessage(
        clientId: clientId,
        senderId: senderId,
        body: body,
        createdAt: createdAt,
        mine: mine,
        id: id,
        seq: seq,
        status: status ?? this.status,
        failure: failure ?? this.failure,
        retryable: retryable ?? this.retryable,
      );
}

class ChatState {
  const ChatState({this.messages = const [], this.loading = true, this.error});

  /// Oldest first: what the server stored in `seq` order, then what is still being sent.
  final List<ChatMessage> messages;
  final bool loading;
  final String? error;

  ChatState copyWith({List<ChatMessage>? messages, bool? loading, Object? error = _keep}) => ChatState(
        messages: messages ?? this.messages,
        loading: loading ?? this.loading,
        error: identical(error, _keep) ? this.error : error as String?,
      );
}

const _keep = Object();

/// One conversation: its history, new messages as they arrive, and sending.
class ChatController extends Notifier<ChatState> {
  ChatController(this.otherId);

  final String otherId;

  late final String _me = ref.read(currentUserIdProvider) ?? '';
  StreamSubscription<Message>? _live;

  ChatRepository get _repo => ref.read(chatRepositoryProvider);

  @override
  ChatState build() {
    // Listen before loading, so a message that arrives during the load is not missed.
    _live = _repo.incoming(otherId).listen(_onLive);
    ref.onDispose(() => _live?.cancel());
    Future.microtask(_load);
    return const ChatState();
  }

  Future<void> reload() {
    state = state.copyWith(loading: true, error: null);
    return _load();
  }

  Future<void> _load() async {
    try {
      final history = await _repo.fetchMessages(otherId);
      if (!ref.mounted) return;
      var messages = state.messages;
      for (final m in history) {
        messages = _merge(messages, _stored(m));
      }
      state = state.copyWith(messages: messages, loading: false, error: null);
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(loading: false, error: 'Could not load the conversation.');
    }
  }

  void _onLive(Message m) => state = state.copyWith(messages: _merge(state.messages, _stored(m)));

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

  /// Adds [incoming], or replaces the copy that is already there: a message is the
  /// same message when sender and client id match, whether it came from the history,
  /// from the live stream (including the echo of my own send) or from the send call.
  List<ChatMessage> _merge(List<ChatMessage> list, ChatMessage incoming) {
    final others = [
      for (final m in list)
        if (!(m.senderId == incoming.senderId && m.clientId == incoming.clientId)) m,
    ];
    final stored = [...others.where((m) => m.seq != null), if (incoming.seq != null) incoming]
      ..sort((a, b) => a.seq!.compareTo(b.seq!));
    // Messages still being sent keep the order they were written in, after the stored ones.
    final local = [...others.where((m) => m.seq == null), if (incoming.seq == null) incoming];
    return [...stored, ...local];
  }

  void _update(String clientId, ChatMessage Function(ChatMessage) change) {
    state = state.copyWith(messages: [for (final m in state.messages) m.clientId == clientId && m.mine ? change(m) : m]);
  }

  /// Shows the message at once and sends it in the background; if that fails the
  /// message stays, marked as failed, and [retry] sends it again.
  Future<void> send(String text) async {
    final body = text.trim();
    if (body.isEmpty) return;
    final clientId = ref.read(clientIdGeneratorProvider)();
    final pending = ChatMessage(
      clientId: clientId,
      senderId: _me,
      body: body,
      createdAt: DateTime.now(),
      mine: true,
      status: SendStatus.sending,
    );
    state = state.copyWith(messages: _merge(state.messages, pending));
    await _deliver(clientId, body);
  }

  /// Sends a failed message again with the same client id, so it can never be posted twice.
  Future<void> retry(String clientId) async {
    final index = state.messages.indexWhere((m) => m.clientId == clientId && m.mine);
    if (index < 0) return;
    final message = state.messages[index];
    if (message.status != SendStatus.failed || !message.retryable) return;
    _update(clientId, (m) => m.copyWith(status: SendStatus.sending));
    await _deliver(clientId, message.body);
  }

  Future<void> _deliver(String clientId, String body) async {
    try {
      final stored = await _repo.send(otherId, body, clientId);
      if (!ref.mounted) return;
      state = state.copyWith(messages: _merge(state.messages, _stored(stored)));
    } catch (e) {
      if (!ref.mounted) return;
      final failure = e is ChatFailure ? e : null;
      // If the live copy already confirmed it, the failure is stale news.
      _update(
        clientId,
        (m) => m.status == SendStatus.sent
            ? m
            : m.copyWith(
                status: SendStatus.failed,
                failure: failure?.message ?? 'Not sent. Check your connection.',
                retryable: failure?.retryable ?? true,
              ),
      );
    }
  }
}

final chatControllerProvider = NotifierProvider.autoDispose.family<ChatController, ChatState, String>(ChatController.new);

/// The chat list: the caller's matches, most recent activity first.
final conversationsProvider = FutureProvider.autoDispose<List<Conversation>>(
  (ref) => ref.watch(chatRepositoryProvider).fetchConversations(),
  retry: (_, _) => null, // the screen has its own "Try again"
);
