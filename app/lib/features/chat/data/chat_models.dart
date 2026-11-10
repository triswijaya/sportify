/// One match in the chat list, with the latest message if there is one.
class Conversation {
  const Conversation({
    required this.otherId,
    required this.username,
    required this.displayName,
    required this.matchedAt,
    this.lastBody,
    this.lastAt,
    this.lastSenderId,
  });

  /// One row of `my_conversations`.
  factory Conversation.fromJson(Map<String, dynamic> json) => Conversation(
        otherId: json['other_id'] as String,
        username: json['username'] as String,
        displayName: json['display_name'] as String,
        matchedAt: DateTime.parse(json['matched_at'] as String),
        lastBody: json['last_body'] as String?,
        lastAt: json['last_at'] == null ? null : DateTime.parse(json['last_at'] as String),
        lastSenderId: json['last_sender'] as String?,
      );

  final String otherId;
  final String username;
  final String displayName;
  final DateTime matchedAt;
  final String? lastBody;
  final DateTime? lastAt;
  final String? lastSenderId;
}

/// A message as the server stored it.
class Message {
  const Message({
    required this.id,
    required this.seq,
    required this.senderId,
    required this.body,
    required this.createdAt,
    required this.clientId,
  });

  /// A row of `messages`, from a query, from `send_message` or from a realtime event.
  factory Message.fromJson(Map<String, dynamic> json) => Message(
        id: json['id'] as String,
        seq: (json['seq'] as num).toInt(),
        senderId: json['sender_id'] as String,
        body: json['body'] as String,
        createdAt: DateTime.parse(json['created_at'] as String),
        clientId: json['client_id'] as String,
      );

  final String id;

  /// Strict order within a conversation.
  final int seq;
  final String senderId;
  final String body;
  final DateTime createdAt;

  /// Chosen by the sender's device; makes a retried send harmless.
  final String clientId;
}
