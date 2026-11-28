import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase.dart';
import 'chat_models.dart';
import 'chat_outbox.dart';

enum ChatFailureKind { notMatched, invalidMessage, unknown }

/// A failure the UI can show as is: the message is already for the user.
class ChatFailure implements SendFailure {
  const ChatFailure(this.kind, this.message);

  final ChatFailureKind kind;
  @override
  final String message;

  /// Whether sending the same message again could work. A refusal by the database
  /// rules would be refused again; a dropped connection may not be.
  @override
  bool get retryable => kind == ChatFailureKind.unknown;

  @override
  String toString() => 'ChatFailure($kind)';
}

/// Maps the database error codes of `send_message` (see supabase/migrations/..._chat.sql).
/// Unknown codes get a generic message on purpose: server text can reveal internals.
ChatFailure chatFailureFrom(PostgrestException e) => switch (e.code) {
      'CH001' => const ChatFailure(ChatFailureKind.notMatched, 'You can only message someone you matched with.'),
      '23514' => const ChatFailure(ChatFailureKind.invalidMessage, 'Messages must be 1 to 2,000 characters.'),
      _ => const ChatFailure(ChatFailureKind.unknown, 'Not sent. Check your connection.'),
    };

/// The only place that reads and writes chat. [myId] is the signed-in user.
class ChatRepository {
  ChatRepository(this._client, {required this._myId});

  final SupabaseClient _client;
  final String Function() _myId;

  /// A conversation is stored as the pair of ids, smaller id first (as in the database).
  (String low, String high) _pair(String otherId) {
    final me = _myId();
    return me.compareTo(otherId) < 0 ? (me, otherId) : (otherId, me);
  }

  Future<List<Conversation>> fetchConversations() async {
    final rows = await _client.rpc('my_conversations');
    return [for (final row in rows as List<dynamic>) Conversation.fromJson(row as Map<String, dynamic>)];
  }

  /// How many messages one request returns. A shorter page means there is nothing older.
  static const pageSize = 200;

  /// One page of the conversation, oldest first: the latest messages, or with [beforeSeq] the ones
  /// just before it (to scroll back). Paged by `seq`, not by offset, so messages arriving meanwhile
  /// cannot shift the pages and repeat or skip one.
  Future<List<Message>> fetchMessages(String otherId, {int? beforeSeq}) async {
    final (low, high) = _pair(otherId);
    var query = _client
        .from('messages')
        .select('id, seq, sender_id, body, client_id, created_at')
        .eq('user_low', low)
        .eq('user_high', high);
    if (beforeSeq != null) query = query.lt('seq', beforeSeq);
    final rows = await query
        // Newest first to take the latest page; descending is also the Dart client's default, so say it.
        .order('seq', ascending: false)
        .limit(pageSize);
    return rows.reversed.map(Message.fromJson).toList();
  }

  /// New messages of this conversation as they are stored, over a realtime connection.
  /// Listening opens the connection; cancelling closes it.
  ///
  /// [onSubscribed] is called every time the connection is established, including after
  /// it dropped and came back. Messages sent while it was down are not replayed, so the
  /// caller should fetch what it missed.
  Stream<Message> incoming(String otherId, {void Function()? onSubscribed}) {
    final (low, high) = _pair(otherId);
    final controller = StreamController<Message>();
    RealtimeChannel? channel;

    controller.onListen = () {
      channel = _client
          .channel('chat:$low:$high')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'messages',
            // A realtime filter can test one column; the other half of the pair is checked here.
            filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'user_low', value: low),
            callback: (payload) {
              final row = payload.newRecord;
              if (row['user_high'] == high) controller.add(Message.fromJson(row));
            },
          )
          .subscribe((status, _) {
            if (status == RealtimeSubscribeStatus.subscribed) onSubscribed?.call();
          });
    };
    controller.onCancel = () async {
      final open = channel;
      if (open != null) await _client.removeChannel(open);
    };
    return controller.stream;
  }

  /// Sends a message. Sending the same [clientId] again stores one message, so a
  /// retry is safe even if the first attempt did reach the server.
  Future<Message> send(String otherId, String body, String clientId) async {
    try {
      final row = await _client.rpc('send_message', params: {'p_to': otherId, 'p_body': body, 'p_client_id': clientId});
      return Message.fromJson(row as Map<String, dynamic>);
    } on PostgrestException catch (e) {
      throw chatFailureFrom(e);
    }
  }
}

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return ChatRepository(client, myId: () => client.auth.currentUser!.id);
});
