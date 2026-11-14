import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'intro_seen';

/// Whether the person has already been through the four intro screens. They see them once, on the first launch, and
/// again only after the app's data is cleared.
class IntroSeen extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async => (await SharedPreferences.getInstance()).getBool(_key) ?? false;

  /// Remembers that the intro is done, and moves on at once without waiting for the disk.
  Future<void> markSeen() async {
    state = const AsyncData(true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
  }
}

final introSeenProvider = AsyncNotifierProvider<IntroSeen, bool>(IntroSeen.new);
