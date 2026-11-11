import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase.dart';

/// The platform names the database accepts (see `device_tokens` in supabase/migrations).
String platformName(TargetPlatform platform) => platform == TargetPlatform.iOS ? 'ios' : 'android';

/// The only place that tells the server which devices are mine.
class DeviceRepository {
  const DeviceRepository(this._client);

  final SupabaseClient _client;

  /// Registering a token that is already stored changes nothing, so this is safe on every start.
  /// A token that belonged to someone else moves to me.
  Future<void> register(String token, String platform) =>
      _client.rpc('register_device_token', params: {'p_token': token, 'p_platform': platform});

  /// Stops notifications for me on this device (when I sign out).
  Future<void> unregister(String token) => _client.rpc('unregister_device_token', params: {'p_token': token});
}

final deviceRepositoryProvider = Provider<DeviceRepository>(
  (ref) => DeviceRepository(ref.watch(supabaseClientProvider)),
);
