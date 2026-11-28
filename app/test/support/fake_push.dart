import 'dart:async';

import 'package:sportify/features/push/data/device_repository.dart';
import 'package:sportify/features/push/data/push_notifier.dart';
import 'package:sportify/features/push/data/push_service.dart';

/// Stands in for Firebase so tests decide what the person and the provider do.
class FakePushService implements PushService {
  bool allowed = true;
  String? currentToken = 'token-1234567890123456';
  var permissionRequests = 0;

  /// Thrown by [token], as Firebase does when it cannot reach its servers.
  Object? tokenError;

  final _refreshes = StreamController<String>.broadcast();
  final _taps = StreamController<PushTarget>.broadcast();

  void refresh(String token) => _refreshes.add(token);
  void tap(PushTarget target) => _taps.add(target);

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return allowed;
  }

  @override
  Future<String?> token() async {
    if (tokenError != null) throw tokenError!;
    return currentToken;
  }

  @override
  Stream<String> get tokenRefreshes => _refreshes.stream;

  @override
  Stream<PushTarget> get taps => _taps.stream;
}

/// Records what the app tells the server about devices.
class FakeDeviceRepository implements DeviceRepository {
  final registered = <({String token, String platform})>[];
  final unregistered = <String>[];

  /// Thrown by the matching call when set.
  Object? registerError;
  Object? unregisterError;

  @override
  Future<void> register(String token, String platform) async {
    if (registerError != null) throw registerError!;
    registered.add((token: token, platform: platform));
  }

  @override
  Future<void> unregister(String token) async {
    if (unregisterError != null) throw unregisterError!;
    unregistered.add(token);
  }
}

/// Records which messages the app asked to have pushed.
class FakePushNotifier implements PushNotifier {
  final calls = <({PushKind kind, String messageId})>[];

  @override
  Future<bool> notify(PushKind kind, String messageId) async {
    calls.add((kind: kind, messageId: messageId));
    return true;
  }
}
