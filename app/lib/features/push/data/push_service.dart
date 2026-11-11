import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where a tapped notification should take the person.
sealed class PushTarget {
  const PushTarget();
}

/// The chat of one open play.
final class GameChatTarget extends PushTarget {
  const GameChatTarget(this.gameId);

  final String gameId;
}

/// The one-to-one chat with the person who wrote.
final class DirectChatTarget extends PushTarget {
  const DirectChatTarget(this.otherId);

  final String otherId;
}

/// Reads the `data` the send-push function attaches to a notification (supabase/functions/send-push).
/// Null for anything this app version does not know, so an unknown notification never crashes it.
PushTarget? parsePushData(Map<String, dynamic> data) {
  final id = switch (data['type']) {
    'game_message' => data['game_id'],
    'direct_message' => data['sender_id'],
    _ => null,
  };
  if (id is! String || id.isEmpty) return null;
  return data['type'] == 'game_message' ? GameChatTarget(id) : DirectChatTarget(id);
}

/// What the app needs from the push provider (Firebase Cloud Messaging). The rest of the app only
/// knows this, so tests use a fake and the provider can be swapped without touching them.
abstract class PushService {
  /// Asks the person to allow notifications. True when they are allowed.
  Future<bool> requestPermission();

  /// This installation's address for notifications, or null when there is none (no permission, no
  /// Google Play services, or push is not set up in this build).
  Future<String?> token();

  /// A new token, because the old one was replaced.
  Stream<String> get tokenRefreshes;

  /// Notifications the person tapped, including the one that opened the app from a closed state.
  Stream<PushTarget> get taps;
}

/// The default until a Firebase project is connected (see docs/push-setup.md): no permission, no
/// token, no taps. The rest of the app runs unchanged.
class NoopPushService implements PushService {
  const NoopPushService();

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<String?> token() async => null;

  @override
  Stream<String> get tokenRefreshes => const Stream.empty();

  @override
  Stream<PushTarget> get taps => const Stream.empty();
}

final pushServiceProvider = Provider<PushService>((ref) => const NoopPushService());
