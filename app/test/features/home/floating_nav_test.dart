import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/home/ui/floating_nav.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    double width = 402,
    String? fontFamily,
    NavItem selected = NavItem.dashboard,
  }) {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: fontFamily),
        home: Scaffold(
          body: Stack(
            children: [FloatingNav(selected: selected, onSelect: (_) {}, initial: 'B')],
          ),
        ),
      ),
    );
  }

  testWidgets('shows the five places and lights the chosen one', (tester) async {
    await pump(tester);
    for (final label in ['AI Trainer', 'Swipe', 'Dashboard', 'Socials', 'Profile']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(
      tester.getSemantics(find.byKey(const Key('nav-dashboard'))).flagsCollection.isSelected.toString(),
      contains('isTrue'),
    );
  });

  testWidgets('a label that would not fit shrinks instead of overflowing, even on a very narrow screen', (
    tester,
  ) async {
    await pump(tester, width: 280);
    expect(tester.takeException(), isNull);
    final label = tester.getRect(find.text('Dashboard'));
    final slot = tester.getRect(find.byKey(const Key('nav-dashboard')));
    expect(label.width, lessThanOrEqualTo(slot.width));
  });

  testWidgets('tapping an item reports it', (tester) async {
    NavItem? tapped;
    tester.view.physicalSize = const Size(402, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [FloatingNav(selected: NavItem.swipe, onSelect: (i) => tapped = i, initial: 'B')],
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('nav-profile')));
    expect(tapped, NavItem.profile);
  });
}
