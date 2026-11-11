import 'dart:async';

import 'package:sportify/features/profile/data/account_repository.dart';

/// Stands in for [AccountRepository] so tests never touch the network.
class FakeAccountRepository implements AccountRepository {
  /// Thrown by [deleteAccount] when set.
  Object? error;

  /// When set, the call waits for it (to look at the screen while the request is open).
  Completer<void>? hold;

  var deleteCalls = 0;

  @override
  Future<void> deleteAccount() async {
    deleteCalls++;
    await hold?.future;
    if (error != null) throw error!;
  }
}
