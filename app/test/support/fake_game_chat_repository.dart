import 'dart:async';

import 'package:sportify/features/open_play/data/game_chat_repository.dart';
import 'package:sportify/features/open_play/data/game_message.dart';

/// Stands in for [GameChatRepository] so tests never touch the network. Like the real database it
/// stores each (sender, client id) once, so a retried send returns the message from the first send.
class FakeGameChatRepository implements GameChatRepository {
  FakeGameChatRepository({this.myId = 'me'});

  final String myId;

  /// What fetchMessages returns, per game.
  final history = <String, List<GameMessage>>{};

  /// What fetchDisplayName returns, per user.
  final names = <String, String>{};

  /// Thrown by the matching call when set.
  Object? sendError;
  Object? fetchError;

  /// When set, sends wait for it (to look at the screen while a send is open).
  Completer<void>? hold;

  /// When set, fetchMessages waits for it (to look at the screen while history loads).
  Completer<void>? fetchHold;

  /// Also push each sent message through the live stream, as the real server does.
  bool echoSends = false;

  /// Store the message but fail the call, as when the connection drops after the server took the
  /// message and before its answer arrived.
  bool dropAnswer = false;

  var fetchCalls = 0;
  final nameCalls = <String>[];
  final sent = <({String gameId, String body, String clientId})>[];
  final _stored = <String, GameMessage>{};
  final _live = <String, StreamController<GameMessage>>{};
  final _onSubscribed = <String, void Function()>{};
  var _nextSeq = 1000;

  /// How many distinct messages the server holds.
  int get storedCount => _stored.length;

  StreamController<GameMessage> _controller(String gameId) =>
      _live.putIfAbsent(gameId, () => StreamController<GameMessage>.broadcast());

  /// A message arrives live in [gameId].
  void deliver(String gameId, GameMessage message) => _controller(gameId).add(message);

  /// The live connection for [gameId] was (re)established, as the real one reports.
  void subscribed(String gameId) => _onSubscribed[gameId]?.call();

  @override
  Future<List<GameMessage>> fetchMessages(String gameId, {int? beforeSeq}) async {
    fetchCalls++;
    olderRequests.add(beforeSeq);
    await fetchHold?.future;
    if (fetchError != null) throw fetchError!;
    // Pages like the real query: the latest pageSize messages before beforeSeq, oldest first.
    final all = [...?history[gameId]]..sort((a, b) => a.seq.compareTo(b.seq));
    final before = [for (final m in all) if (beforeSeq == null || m.seq < beforeSeq) m];
    const size = GameChatRepository.pageSize;
    return before.length <= size ? before : before.sublist(before.length - size);
  }

  /// The beforeSeq of each fetchMessages call, null for the latest page.
  final olderRequests = <int?>[];

  @override
  Stream<GameMessage> incoming(String gameId, {void Function()? onSubscribed}) {
    if (onSubscribed != null) _onSubscribed[gameId] = onSubscribed;
    return _controller(gameId).stream;
  }

  @override
  Future<GameMessage> send(String gameId, String body, String clientId) async {
    sent.add((gameId: gameId, body: body, clientId: clientId));
    await hold?.future;
    if (sendError != null && !dropAnswer) throw sendError!;
    final message = _stored.putIfAbsent(
      clientId,
      () => GameMessage(
        id: 'srv-$_nextSeq',
        seq: _nextSeq++,
        senderId: myId,
        body: body,
        createdAt: DateTime.utc(2026, 11, 11, 9),
        clientId: clientId,
      ),
    );
    if (echoSends) _controller(gameId).add(message);
    if (dropAnswer && sendError != null) throw sendError!;
    return message;
  }

  @override
  Future<String?> fetchDisplayName(String userId) async {
    nameCalls.add(userId);
    return names[userId];
  }
}

/// A message from someone else, for history and live delivery.
GameMessage theirs(int seq, String body, {String from = 'u1', String? name = 'Rani', String? clientId}) => GameMessage(
  id: 'srv-$seq',
  seq: seq,
  senderId: from,
  senderName: name,
  body: body,
  createdAt: DateTime.utc(2026, 11, 11, 8),
  clientId: clientId ?? 'their-client-$seq',
);

/// A message already stored for me.
GameMessage mine(int seq, String body, {String? clientId}) => GameMessage(
  id: 'srv-$seq',
  seq: seq,
  senderId: 'me',
  senderName: 'Me',
  body: body,
  createdAt: DateTime.utc(2026, 11, 11, 8),
  clientId: clientId ?? 'my-client-$seq',
);
