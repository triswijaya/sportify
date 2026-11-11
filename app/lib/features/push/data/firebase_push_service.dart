import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'push_service.dart';

/// [PushService] backed by Firebase Cloud Messaging (see docs/push-setup.md).
///
/// Android only for now: an iPhone needs an Apple developer account for APNs, which this project does
/// not have.
class FirebasePushService implements PushService {
  FirebasePushService._();

  /// Starts Firebase and answers with the service that uses it. Where it cannot be used (the web, an
  /// iPhone, or an Android build without `google-services.json`) the answer is [NoopPushService], so the
  /// app runs the same, just without notifications. Never throws.
  static Future<PushService> create() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return const NoopPushService();
    try {
      // With no options, Android reads the configuration the Google services Gradle plugin made from
      // google-services.json. Without that file this throws.
      await Firebase.initializeApp();
      return FirebasePushService._();
    } catch (e) {
      debugPrint('push: Firebase is not set up in this build, so there are no notifications: $e');
      return const NoopPushService();
    }
  }

  FirebaseMessaging get _fcm => FirebaseMessaging.instance;

  @override
  Future<bool> requestPermission() async {
    final settings = await _fcm.requestPermission();
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  // shortcut: getToken() and onTokenRefresh are deprecated for register() and onRegistered, which give a
  // Firebase installation id. The send-push function was written for the classic registration token, so
  // switch only after an installation id is shown to work with it on a real device.
  @override
  Future<String?> token() async {
    try {
      // ignore: deprecated_member_use
      return await _fcm.getToken();
    } catch (e) {
      // For example a phone without Google Play services: there is simply no address to notify.
      debugPrint('push: no token: $e');
      return null;
    }
  }

  @override
  // ignore: deprecated_member_use
  Stream<String> get tokenRefreshes => _fcm.onTokenRefresh;

  /// A notification tapped while the app was in the background, and the one that started the app.
  @override
  Stream<PushTarget> get taps async* {
    final first = await _fcm.getInitialMessage();
    final target = first == null ? null : parsePushData(first.data);
    if (target != null) yield target;

    await for (final message in FirebaseMessaging.onMessageOpenedApp) {
      final target = parsePushData(message.data);
      if (target != null) yield target;
    }
  }
}
