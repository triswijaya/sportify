import 'dart:async';

import 'package:sportify/features/chat/data/chat_models.dart';
import 'package:sportify/features/chat/data/chat_repository.dart';

/// Stands in for [ChatRepository] so tests never touch the network. Like the real
/// database it stores each (sender, client id) once, so a retried send returns the
/// message from the first send.
class FakeChatRepository implements ChatRepository {
  FakeChatRepository({this.myId = 'me', List<Conversation>? conversations, Map<String, List<Message>>? history})
      : conversations = conversations ?? [],
        history = history ?? {};

  final String myId;
  List<Conversation> conversations;

  /// What fetchMessages returns, per other person.
  final Map<String, List<Message>> history;

  /// Thrown by the matching call when set.
  Object? sendError;
  Object? fetchError;
  Object? conversationsError;

  /// When set, sends wait for it (to look at the screen while a send is open).
  Completer<void>? hold;

  /// Also push each sent message through the live stream, as the real server does.
  bool echoSends = false;

  final sent = <({String to, String body, String clientId})>[];
  final _stored = <String, Message>{};
  final _live = <String, StreamController<Message>>{};
  var _nextSeq = 1000;
  var fetchConversationsCalls = 0;

  StreamController<Message> _controller(String other) =>
      _live.putIfAbsent(other, () => StreamController<Message>.broadcast());

  /// A message arrives live from [other].
  void deliver(String other, Message message) => _controller(other).add(message);

  @override
  Future<List<Conversation>> fetchConversations() async {
    fetchConversationsCalls++;
    if (conversationsError != null) throw conversationsError!;
    return conversations;
  }

  @override
  Future<List<Message>> fetchMessages(String otherId) async {
    if (fetchError != null) throw fetchError!;
    return history[otherId] ?? [];
  }

  @override
  Stream<Message> incoming(String otherId) => _controller(otherId).stream;

  @override
  Future<Message> send(String otherId, String body, String clientId) async {
    sent.add((to: otherId, body: body, clientId: clientId));
    await hold?.future;
    if (sendError != null) throw sendError!;
    final message = _stored.putIfAbsent(
      clientId,
      () => Message(
        id: 'srv-$_nextSeq',
        seq: _nextSeq++,
        senderId: myId,
        body: body,
        createdAt: DateTime.utc(2026, 11, 10, 9, 0),
        clientId: clientId,
      ),
    );
    if (echoSends) _controller(otherId).add(message);
    return message;
  }
}

/// A message from someone else, for history and live delivery.
Message theirs(int seq, String body, {String from = 'them', String? clientId}) => Message(
      id: 'srv-$seq',
      seq: seq,
      senderId: from,
      body: body,
      createdAt: DateTime.utc(2026, 11, 10, 8, 0),
      clientId: clientId ?? 'their-client-$seq',
    );

/// A message already stored for me.
Message mine(int seq, String body, {String? clientId}) => Message(
      id: 'srv-$seq',
      seq: seq,
      senderId: 'me',
      body: body,
      createdAt: DateTime.utc(2026, 11, 10, 8, 0),
      clientId: clientId ?? 'my-client-$seq',
    );
