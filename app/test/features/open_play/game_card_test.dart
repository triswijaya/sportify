import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/sport_icon.dart';
import 'package:sportify/core/theme.dart';
import 'package:sportify/features/open_play/data/open_play.dart';
import 'package:sportify/features/open_play/ui/game_card.dart';

import '../../support/fake_open_play_repository.dart';

void main() {
  var joined = 0;
  var opened = 0;

  Future<void> pump(WidgetTester tester, OpenPlay g, {bool isMine = false}) async {
    joined = 0;
    opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: GameCard(game: g, isMine: isMine, onJoin: () => joined++, onOpen: () => opened++),
          ),
        ),
      ),
    );
  }

  Finder inCard(Finder f) => find.descendant(of: find.byType(GameCard), matching: f);

  testWidgets('shows the sport, status, title, when, host, where and how full', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, game('a', title: 'Evening doubles', players: 2, maxPlayers: 4));

    expect(inCard(find.text('BADMINTON')), findsOneWidget);
    expect(inCard(find.text('Open')), findsOneWidget);
    expect(inCard(find.text('Evening doubles')), findsOneWidget);
    expect(inCard(find.text(formatStart(DateTime.utc(2026, 11, 14, 11).toLocal()))), findsOneWidget);
    expect(inCard(find.text('Rani')), findsOneWidget);
    expect(inCard(find.text('GOR Senayan')), findsOneWidget);
    expect(inCard(find.text('2/4')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('2 of 4 players')), findsOneWidget);
    expect(inCard(find.byIcon(sportIcon('badminton'))), findsWidgets);
    semantics.dispose();
  });

  testWidgets('a full game says Full and cannot be joined', (tester) async {
    await pump(tester, game('a', players: 4, maxPlayers: 4));

    expect(inCard(find.text('Open')), findsNothing);
    expect(inCard(find.text('Full')), findsNWidgets(2)); // the status and the button
    expect(tester.widget<FilledButton>(find.byKey(const Key('join-a'))).onPressed, isNull);
  });

  testWidgets('Join joins, and the rest of the card opens the game', (tester) async {
    await pump(tester, game('a'));

    await tester.tap(find.byKey(const Key('join-a')));
    expect((joined, opened), (1, 0));

    await tester.tap(find.text('Evening doubles'));
    expect((joined, opened), (1, 1));
  });

  testWidgets('a game I am in says Joined and cannot be joined again', (tester) async {
    await pump(tester, game('a', joined: true));

    expect(inCard(find.text('Joined')), findsOneWidget);
    expect(inCard(find.text('YOURS')), findsNothing);
    expect(tester.widget<FilledButton>(find.byKey(const Key('join-a'))).onPressed, isNull);
  });

  testWidgets('a game I host is marked Yours and offers Manage', (tester) async {
    await pump(tester, game('a', joined: true), isMine: true);

    expect(inCard(find.text('YOURS')), findsOneWidget);
    expect(inCard(find.text('Manage')), findsOneWidget);
    expect(inCard(find.text('Joined')), findsNothing);
  });

  testWidgets('a long title and venue do not overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pump(tester, game('a', title: 'A very long game title ' * 6));

    expect(tester.takeException(), isNull);
  });

  test('every sport has an icon, and unknown ones fall back', () {
    expect(sportIcon('football'), Icons.sports_soccer);
    expect(sportIcon('running'), Icons.directions_run);
    expect(sportIcon('something_new'), Icons.sports);
  });
}
