import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/state/auth_providers.dart';
import '../data/device_repository.dart';
import '../data/push_service.dart';

/// Keeps the server's list of my devices right: this device is on it while I am signed in, and off it
/// once I sign out, so a phone handed to someone else never shows my notifications.
///
/// shortcut: a registration that fails (offline) is tried again only the next time the app starts.
class PushRegistrar {
  PushRegistrar({required this._service, required this._devices, required this._hooks});

  final PushService _service;
  // Looked up only when there is a token to send: without push set up, the server is never needed.
  final DeviceRepository Function() _devices;
  final SignOutHooks _hooks;

  var _started = false;
  String? _token;
  StreamSubscription<String>? _refreshes;

  /// Asks for permission and registers this device. Safe to call again: only the first call does anything.
  /// Never throws; the app works without notifications.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    _hooks.add(unregister);
    try {
      _refreshes = _service.tokenRefreshes.listen(_register);
      if (!await _service.requestPermission()) return;
      final token = await _service.token();
      if (token != null) await _register(token);
    } catch (e) {
      debugPrint('push: could not set up notifications: $e');
    }
  }

  Future<void> _register(String token) async {
    try {
      await _devices().register(token, platformName(defaultTargetPlatform));
      _token = token;
    } catch (e) {
      debugPrint('push: could not register this device: $e');
    }
  }

  /// Takes this device off my account on the server. Runs before sign-out, while the session still
  /// works. A later sign-in starts again.
  Future<void> unregister() async {
    final token = _token;
    _token = null;
    _started = false;
    _hooks.remove(unregister);
    unawaited(_refreshes?.cancel());
    _refreshes = null;
    if (token == null) return;
    try {
      await _devices().unregister(token).timeout(const Duration(seconds: 3));
    } catch (e) {
      debugPrint('push: could not unregister this device: $e');
    }
  }
}

final pushRegistrarProvider = Provider<PushRegistrar>((ref) {
  final registrar = PushRegistrar(
    service: ref.watch(pushServiceProvider),
    devices: () => ref.read(deviceRepositoryProvider),
    hooks: ref.watch(signOutHooksProvider),
  );
  ref.onDispose(() => registrar._refreshes?.cancel());
  return registrar;
});

/// Notifications the person tapped, for the home page to open the right chat.
final pushTapsProvider = StreamProvider<PushTarget>((ref) => ref.watch(pushServiceProvider).taps);
