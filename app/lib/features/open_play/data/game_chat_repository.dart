import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase.dart';
import '../../chat/data/chat_outbox.dart';
import 'game_message.dart';

enum GameChatFailureKind { notInGame, invalidMessage, unknown }

/// A failure the UI can show as is: the message is already for the user.
class GameChatFailure implements SendFailure {
  const GameChatFailure(this.kind, this.message);

  final GameChatFailureKind kind;
  @override
  final String message;

  /// Whether sending the same message again could work. A refusal by the database
  /// rules would be refused again; a dropped connection may not be.
  @override
  bool get retryable => kind == GameChatFailureKind.unknown;

  @override
  String toString() => 'GameChatFailure($kind)';
}

/// Maps the database error codes of `send_game_message` (see supabase/migrations/..._game_chat.sql).
/// Unknown codes get a generic message on purpose: server text can reveal internals.
GameChatFailure gameChatFailureFrom(PostgrestException e) => switch (e.code) {
  'GC001' => const GameChatFailure(GameChatFailureKind.notInGame, "You're not in this game anymore."),
  '23514' => const GameChatFailure(GameChatFailureKind.invalidMessage, 'Messages must be 1 to 2,000 characters.'),
  _ => const GameChatFailure(GameChatFailureKind.unknown, 'Not sent. Check your connection.'),
};

/// The only place that reads and writes game chat.
class GameChatRepository {
  const GameChatRepository(this._client);

  final SupabaseClient _client;

  /// How many messages one request returns. A shorter page means there is nothing older.
  static const pageSize = 200;

  /// One page of a game's messages with their senders' names, oldest first: the latest, or with
  /// [beforeSeq] the ones just before it. Paged by `seq`, so new messages cannot shift the pages.
  Future<List<GameMessage>> fetchMessages(String gameId, {int? beforeSeq}) async {
    var query = _client
        .from('game_messages')
        .select('id, seq, sender_id, body, client_id, created_at, profiles(display_name)')
        .eq('open_play_id', gameId);
    if (beforeSeq != null) query = query.lt('seq', beforeSeq);
    final rows = await query
        // Newest first to take the latest page; descending is also the Dart client's default, so say it.
        .order('seq', ascending: false)
        .limit(pageSize);
    return rows.reversed.map(GameMessage.fromJson).toList();
  }

  /// New messages of this game as they are stored, over a realtime connection. Listening opens
  /// the connection; cancelling closes it.
  ///
  /// [onSubscribed] is called every time the connection is established, including after it
  /// dropped and came back. Messages sent while it was down are not replayed, so the caller
  /// should fetch what it missed.
  Stream<GameMessage> incoming(String gameId, {void Function()? onSubscribed}) {
    final controller = StreamController<GameMessage>();
    RealtimeChannel? channel;

    controller.onListen = () {
      channel = _client
          .channel('game-chat:$gameId')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'game_messages',
            filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'open_play_id', value: gameId),
            callback: (payload) => controller.add(GameMessage.fromJson(payload.newRecord)),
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

  /// Sends a message. Sending the same [clientId] again stores one message, so a retry is safe
  /// even if the first attempt did reach the server.
  Future<GameMessage> send(String gameId, String body, String clientId) async {
    try {
      final row = await _client.rpc(
        'send_game_message',
        params: {'p_open_play_id': gameId, 'p_body': body, 'p_client_id': clientId},
      );
      return GameMessage.fromJson(row as Map<String, dynamic>);
    } on PostgrestException catch (e) {
      throw gameChatFailureFrom(e);
    }
  }

  /// A live message carries no name, so this looks one up. Null if there is no such profile.
  Future<String?> fetchDisplayName(String userId) async {
    final row = await _client.from('profiles').select('display_name').eq('id', userId).maybeSingle();
    return row?['display_name'] as String?;
  }
}

final gameChatRepositoryProvider = Provider<GameChatRepository>(
  (ref) => GameChatRepository(ref.watch(supabaseClientProvider)),
);
