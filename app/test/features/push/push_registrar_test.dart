import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/push/data/device_repository.dart';
import 'package:sportify/features/push/data/push_service.dart';
import 'package:sportify/features/push/state/push_registrar.dart';

import '../../support/fake_push.dart';

void main() {
  late FakePushService service;
  late FakeDeviceRepository devices;
  late ProviderContainer container;

  PushRegistrar registrar() => container.read(pushRegistrarProvider);

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    service = FakePushService();
    devices = FakeDeviceRepository();
    container = ProviderContainer(
      overrides: [pushServiceProvider.overrideWithValue(service), deviceRepositoryProvider.overrideWithValue(devices)],
    );
    addTearDown(() {
      container.dispose();
      debugDefaultTargetPlatformOverride = null;
    });
  });

  test('start asks for permission and registers this device', () async {
    await registrar().start();

    expect(service.permissionRequests, 1);
    expect(devices.registered, [(token: 'token-1234567890123456', platform: 'android')]);
  });

  test('without permission nothing is registered', () async {
    service.allowed = false;
    await registrar().start();

    expect(devices.registered, isEmpty);
  });

  test('without a token (no Play services, or push not set up) nothing is registered', () async {
    service.currentToken = null;
    await registrar().start();

    expect(devices.registered, isEmpty);
  });

  test('starting twice registers once', () async {
    await registrar().start();
    await registrar().start();

    expect(service.permissionRequests, 1);
    expect(devices.registered, hasLength(1));
  });

  test('a replaced token is registered too', () async {
    await registrar().start();
    service.refresh('token-replaced-0000000000');
    await pumpEventQueue();

    expect(devices.registered.map((r) => r.token), ['token-1234567890123456', 'token-replaced-0000000000']);
  });

  test('a registration that fails does not break the app', () async {
    devices.registerError = StateError('offline');
    await registrar().start(); // does not throw

    expect(devices.registered, isEmpty);
  });

  test('signing out forgets this device on the server first', () async {
    await registrar().start();
    await container.read(signOutHooksProvider).run();

    expect(devices.unregistered, ['token-1234567890123456']);
  });

  test('after signing out, the next person who signs in registers again', () async {
    await registrar().start();
    await container.read(signOutHooksProvider).run();
    await registrar().start();

    expect(devices.registered, hasLength(2));
  });

  test('a failed unregister does not stop signing out', () async {
    await registrar().start();
    devices.unregisterError = StateError('offline');

    await container.read(signOutHooksProvider).run(); // does not throw
  });

  test('without a registered device there is nothing to forget', () async {
    await container.read(signOutHooksProvider).run();
    expect(devices.unregistered, isEmpty);
  });

  test('an iPhone registers as ios', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await registrar().start();

    expect(devices.registered.single.platform, 'ios');
  });
}
