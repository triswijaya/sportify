import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/push/data/firebase_push_service.dart';
import 'package:sportify/features/push/data/push_service.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('where Firebase cannot start, the app runs without notifications instead of failing', () async {
    // The test environment has no Firebase plugin, which is what a build without google-services.json
    // looks like: starting Firebase throws.
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(await FirebasePushService.create(), isA<NoopPushService>());
  });

  test('only Android uses Firebase for now: iPhone builds have no Apple developer account for APNs', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(await FirebasePushService.create(), isA<NoopPushService>());
  });
}
