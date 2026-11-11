/// A message in a game's chat, as the server stored it.
class GameMessage {
  const GameMessage({
    required this.id,
    required this.seq,
    required this.senderId,
    required this.body,
    required this.createdAt,
    required this.clientId,
    this.senderName,
  });

  /// A row of `game_messages`: from a query (which also embeds the sender's profile), from
  /// `send_game_message`, or from a realtime event (no profile in the last two).
  factory GameMessage.fromJson(Map<String, dynamic> json) => GameMessage(
    id: json['id'] as String,
    seq: (json['seq'] as num).toInt(),
    senderId: json['sender_id'] as String,
    body: json['body'] as String,
    createdAt: DateTime.parse(json['created_at'] as String),
    clientId: json['client_id'] as String,
    senderName: (json['profiles'] as Map<String, dynamic>?)?['display_name'] as String?,
  );

  final String id;

  /// Strict order within the whole table, so also within a game.
  final int seq;
  final String senderId;
  final String body;
  final DateTime createdAt;

  /// Chosen by the sender's device; makes a retried send harmless.
  final String clientId;

  /// Null when the row did not come with the sender's profile.
  final String? senderName;
}
