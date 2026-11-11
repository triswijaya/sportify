import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/env.dart';
import '../../../core/supabase.dart';

enum PushKind {
  gameMessage('game_message'),
  directMessage('direct_message');

  const PushKind(this.wire);

  final String wire;
}

/// Asks the `send-push` Edge Function (supabase/functions/send-push) to notify the other people about a
/// message I wrote. It checks that I wrote it and pushes it only once, so asking again is harmless.
class PushNotifier {
  const PushNotifier({
    required this._client,
    required this._baseUrl,
    required this._publishableKey,
    required this._accessToken,
  });

  final http.Client _client;
  final String _baseUrl;
  final String _publishableKey;
  final String? Function() _accessToken;

  /// True when the function answered. Never throws: the message is already stored, so a
  /// notification that does not go out must not look like a message that did not.
  Future<bool> notify(PushKind kind, String messageId) async {
    try {
      final token = _accessToken();
      if (token == null) return false;
      final response = await _client
          .post(
            Uri.parse('$_baseUrl/functions/v1/send-push'),
            headers: {'Authorization': 'Bearer $token', 'apikey': _publishableKey, 'Content-Type': 'application/json'},
            body: '{"kind":"${kind.wire}","message_id":"$messageId"}',
          )
          .timeout(const Duration(seconds: 15));
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('push: could not ask for a notification: $e');
      return false;
    }
  }
}

final pushNotifierProvider = Provider<PushNotifier>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return PushNotifier(
    client: client,
    baseUrl: Env.supabaseUrl,
    publishableKey: Env.supabasePublishableKey,
    accessToken: () => ref.read(supabaseClientProvider).auth.currentSession?.accessToken,
  );
});
