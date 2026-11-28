import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/onboarding/state/username_check.dart';
import 'package:sportify/features/profile/data/profile_repository.dart';

import '../../support/fake_profile_repository.dart';

/// Answers isUsernameTaken only when the test says so, to check answers that arrive out of order.
class _SlowRepository extends FakeProfileRepository {
  final pending = <String, Completer<bool>>{};
  var asked = <String>[];

  @override
  Future<bool> isUsernameTaken(String username) {
    asked.add(username);
    return (pending[username] = Completer<bool>()).future;
  }
}

void main() {
  late FakeProfileRepository repo;
  late ProviderContainer container;

  ProviderContainer make(FakeProfileRepository r) {
    repo = r;
    final c = ProviderContainer(
      overrides: [profileRepositoryProvider.overrideWithValue(r), usernameCheckDelayProvider.overrideWithValue(Duration.zero)],
    );
    addTearDown(c.dispose);
    // Keep the auto-disposed checker alive for the whole test.
    c.listen(usernameCheckProvider, (_, _) {});
    return c;
  }

  UsernameCheck read() => container.read(usernameCheckProvider);
  void type(String text) => container.read(usernameCheckProvider.notifier).check(text);
  Future<void> settle() => Future<void>.delayed(Duration.zero).then((_) => pumpEventQueue());

  setUp(() => container = make(FakeProfileRepository()));

  test('starts empty and goes back to empty when the field is cleared', () async {
    expect(read().status, UsernameStatus.empty);
    type('tris');
    type('   ');
    await settle();
    expect(read().status, UsernameStatus.empty);
  });

  test('a bad format is reported at once, without asking the server', () async {
    final slow = _SlowRepository();
    container = make(slow);
    type('ab');
    await settle();

    expect(read().status, UsernameStatus.invalid);
    expect(slow.asked, isEmpty);
  });

  test('a free name is available, a used one is taken', () async {
    repo.takenUsernames.add('tris');

    type('budi');
    expect(read().status, UsernameStatus.checking);
    await settle();
    expect(read().status, UsernameStatus.available);

    type('tris');
    await settle();
    expect(read().status, UsernameStatus.taken);
    expect(read().message, 'That username is taken.');
  });

  test('checks the lowercase, trimmed name the profile will get', () async {
    final slow = _SlowRepository();
    container = make(slow);
    type('  Tris_W ');
    await settle();

    expect(slow.asked, ['tris_w']);
  });

  test('an answer for an older name never overwrites the newer one', () async {
    final slow = _SlowRepository();
    container = make(slow);

    type('tris');
    await settle();
    type('budi');
    await settle();
    slow.pending['budi']!.complete(false);
    await settle();
    slow.pending['tris']!.complete(true); // late answer for the old name
    await settle();

    expect(read().status, UsernameStatus.available);
  });

  test('offline says nothing instead of guessing', () async {
    final slow = _SlowRepository();
    container = make(slow);
    type('tris');
    await settle();
    slow.pending['tris']!.completeError(StateError('offline'));
    await settle();

    expect(read().status, UsernameStatus.unknown);
    expect(read().message, isNull);
  });
}
