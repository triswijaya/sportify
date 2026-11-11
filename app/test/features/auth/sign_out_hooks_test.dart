import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/auth/data/auth_repository.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';

import '../../support/fake_auth_repository.dart';

void main() {
  late FakeAuthRepository auth;
  late ProviderContainer container;
  late List<String> order;

  setUp(() {
    auth = FakeAuthRepository();
    order = [];
    container = ProviderContainer(overrides: [authRepositoryProvider.overrideWithValue(auth)]);
    addTearDown(container.dispose);
  });

  test('what the app registered for sign-out runs before the session ends', () async {
    container.read(signOutHooksProvider).add(() async => order.add('hook'));
    container.listen(authControllerProvider, (_, _) {}); // keep it alive
    await container.read(authControllerProvider.notifier).signOut();
    order.add('after');

    expect(auth.calls, ['signOut']);
    expect(order, ['hook', 'after']);
  });

  test('a hook that fails does not stop the sign-out', () async {
    container.read(signOutHooksProvider).add(() async => throw StateError('offline'));
    container.listen(authControllerProvider, (_, _) {});
    await container.read(authControllerProvider.notifier).signOut();

    expect(auth.calls, ['signOut']);
    expect(container.read(authControllerProvider).hasError, isFalse);
  });

  test('a hook can be taken away again', () async {
    final hooks = container.read(signOutHooksProvider);
    Future<void> hook() async => order.add('hook');
    hooks.add(hook);
    hooks.remove(hook);
    await hooks.run();

    expect(order, isEmpty);
  });
}
