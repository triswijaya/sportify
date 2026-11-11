import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The places the bottom bar (or the side rail) goes to.
enum AppTab { home, swipe, openPlay, chat, profile }

/// Which tab is showing. Anything in the app can change it, for example a dashboard card that says
/// "Find a game".
class HomeTab extends Notifier<AppTab> {
  @override
  AppTab build() => AppTab.home;

  void select(AppTab tab) => state = tab;
}

final homeTabProvider = NotifierProvider<HomeTab, AppTab>(HomeTab.new);
