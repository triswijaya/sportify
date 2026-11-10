import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/theme.dart';
import 'package:sportify/features/open_play/data/open_play_repository.dart';
import 'package:sportify/features/open_play/ui/create_open_play_page.dart';
import 'package:sportify/features/open_play/ui/open_play_tab.dart';
import 'package:sportify/features/profile/data/models.dart';
import 'package:sportify/features/profile/state/profile_providers.dart';

import '../../support/fake_open_play_repository.dart';

void main() {
  late FakeOpenPlayRepository repo;

  Future<void> openForm(WidgetTester tester) async {
    tester.view.physicalSize = const Size(402, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          openPlayRepositoryProvider.overrideWithValue(repo),
          sportsProvider.overrideWith(
            (ref) async => const [Sport(slug: 'badminton', name: 'Badminton'), Sport(slug: 'running', name: 'Running')],
          ),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: const Scaffold(body: OpenPlayTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-play-create')));
    await tester.pumpAndSettle();
  }

  Future<void> fillForm(WidgetTester tester, {String title = 'Sunday smash'}) async {
    await tester.enterText(find.byKey(const Key('create-title')), title);
    await tester.tap(find.byKey(const Key('create-sport')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Badminton').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create-when-pick')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK')); // date: tomorrow, as offered
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK')); // time: 18:00, as offered
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('create-venue')), 'GOR Senayan');
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const Key('create-submit')));
    await tester.tap(find.byKey(const Key('create-submit')));
    await tester.pumpAndSettle();
  }

  setUp(() => repo = FakeOpenPlayRepository());

  testWidgets('an empty form says what is missing and sends nothing', (tester) async {
    await openForm(tester);
    await submit(tester);

    expect(find.text('Give the game a title.'), findsOneWidget);
    expect(find.text('Choose a sport.'), findsOneWidget);
    expect(find.text('Choose a date and time.'), findsOneWidget);
    expect(find.text('Say where the game is.'), findsOneWidget);
    expect(repo.createCalls, isEmpty);
  });

  testWidgets('a title of only spaces is not a title', (tester) async {
    await openForm(tester);
    await fillForm(tester, title: '   ');
    await submit(tester);

    expect(find.text('Give the game a title.'), findsOneWidget);
    expect(repo.createCalls, isEmpty);
  });

  testWidgets('creating a game sends the details, closes the form and shows the game', (tester) async {
    await openForm(tester);
    await fillForm(tester);
    await tester.tap(find.byKey(const Key('create-players-plus')));
    await tester.pump();
    await submit(tester);

    final call = repo.createCalls.single;
    expect((call.sport, call.title, call.venue, call.maxPlayers), ('badminton', 'Sunday smash', 'GOR Senayan', 5));
    expect(call.startsAt.isAfter(DateTime.now()), isTrue);
    expect(find.byType(CreateOpenPlayPage), findsNothing);
    expect(find.text('Game created.'), findsOneWidget);
    expect(find.text('Sunday smash'), findsOneWidget); // the list was refreshed
  });

  testWidgets('trims the title and venue before sending', (tester) async {
    await openForm(tester);
    await fillForm(tester, title: '  Sunday smash  ');
    await tester.enterText(find.byKey(const Key('create-venue')), '  GOR Senayan ');
    await submit(tester);

    expect((repo.createCalls.single.title, repo.createCalls.single.venue), ('Sunday smash', 'GOR Senayan'));
  });

  testWidgets('a refusal stays on the form with the reason, and the button works again', (tester) async {
    repo.createError = const OpenPlayFailure(OpenPlayFailureKind.invalid, 'The start time must be in the future.');
    await openForm(tester);
    await fillForm(tester);
    await submit(tester);

    expect(find.byType(CreateOpenPlayPage), findsOneWidget);
    expect(find.byKey(const Key('create-error')), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const Key('create-submit'))).onPressed, isNotNull);
    expect(find.text('Sunday smash'), findsOneWidget); // what was typed is kept

    repo.createError = null;
    await submit(tester);
    expect(find.byType(CreateOpenPlayPage), findsNothing);
    expect(repo.createCalls, hasLength(2));
  });

  testWidgets('pressing Create twice while it is sending sends one request', (tester) async {
    repo.hold = Completer<void>();
    await openForm(tester);
    await fillForm(tester);
    await tester.ensureVisible(find.byKey(const Key('create-submit')));
    await tester.tap(find.byKey(const Key('create-submit')));
    await tester.pump();

    expect(tester.widget<FilledButton>(find.byKey(const Key('create-submit'))).onPressed, isNull);
    expect(repo.createCalls, hasLength(1));

    repo.hold!.complete();
    await tester.pumpAndSettle();
    expect(repo.createCalls, hasLength(1));
  });

  testWidgets('players stay between 2 and 100', (tester) async {
    await openForm(tester);
    final minus = find.byKey(const Key('create-players-minus'));

    await tester.tap(minus);
    await tester.tap(minus);
    await tester.pump();
    expect(tester.widget<Text>(find.byKey(const Key('create-players'))).data, '2');
    expect(tester.widget<IconButton>(minus).onPressed, isNull);
  });
}
