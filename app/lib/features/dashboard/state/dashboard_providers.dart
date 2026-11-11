import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The time, refreshed every minute, so "in 20 min" does not go stale while the dashboard is open.
final nowProvider = StreamProvider.autoDispose<DateTime>((ref) async* {
  yield DateTime.now();
  yield* Stream.periodic(const Duration(minutes: 1), (_) => DateTime.now());
});
