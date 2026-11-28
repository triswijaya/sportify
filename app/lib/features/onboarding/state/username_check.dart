import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profile/data/profile_rules.dart';
import '../../profile/data/profile_repository.dart';

enum UsernameStatus { empty, invalid, checking, available, taken, unknown }

/// What is known about the username being typed. [message] is for the person to read.
class UsernameCheck {
  const UsernameCheck(this.status, [this.message]);

  final UsernameStatus status;
  final String? message;
}

/// How long typing must pause before the server is asked. Zero in tests.
final usernameCheckDelayProvider = Provider<Duration>((ref) => const Duration(milliseconds: 400));

/// Checks a username while it is typed: the format at once, whether it is free after a pause.
///
/// Only a hint: someone can take the name between this check and Finish, so Finish checks again and
/// the database's unique constraint has the last word.
class UsernameChecker extends Notifier<UsernameCheck> {
  Timer? _timer;
  // Each keystroke gets a number; an answer for an older one arrives too late and is dropped.
  var _latest = 0;

  @override
  UsernameCheck build() {
    ref.onDispose(() => _timer?.cancel());
    return const UsernameCheck(UsernameStatus.empty);
  }

  void check(String input) {
    _timer?.cancel();
    final attempt = ++_latest;
    final name = input.trim().toLowerCase();

    if (name.isEmpty) {
      state = const UsernameCheck(UsernameStatus.empty);
      return;
    }
    final invalid = usernameError(name);
    if (invalid != null) {
      state = UsernameCheck(UsernameStatus.invalid, invalid);
      return;
    }

    state = const UsernameCheck(UsernameStatus.checking, 'Checking...');
    _timer = Timer(ref.read(usernameCheckDelayProvider), () async {
      UsernameCheck result;
      try {
        final taken = await ref.read(profileRepositoryProvider).isUsernameTaken(name);
        result = taken
            ? const UsernameCheck(UsernameStatus.taken, 'That username is taken.')
            : const UsernameCheck(UsernameStatus.available, 'Available');
      } catch (_) {
        // Offline: say nothing rather than guess; Finish checks again.
        result = const UsernameCheck(UsernameStatus.unknown);
      }
      if (ref.mounted && attempt == _latest) state = result;
    });
  }
}

final usernameCheckProvider = NotifierProvider.autoDispose<UsernameChecker, UsernameCheck>(UsernameChecker.new);
