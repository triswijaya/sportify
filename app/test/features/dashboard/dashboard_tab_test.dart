import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/theme.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/chat/data/chat_models.dart';
import 'package:sportify/features/chat/data/chat_repository.dart';
import 'package:sportify/features/chat/data/chat_store.dart';
import 'package:sportify/features/chat/state/chat_controller.dart' show conversationsProvider;
import 'package:sportify/features/chat/state/chat_providers.dart';
import 'package:sportify/features/dashboard/state/dashboard_providers.dart';
import 'package:sportify/features/dashboard/ui/dashboard_tab.dart';
import 'package:sportify/features/home/state/home_tab.dart';
import 'package:sportify/features/open_play/data/open_play_repository.dart';
import 'package:sportify/features/open_play/ui/open_play_detail_page.dart';
import 'package:sportify/features/profile/data/models.dart';
import 'package:sportify/features/profile/state/profile_providers.dart';
import 'package:sportify/features/venues/data/venue_repository.dart';

import '../../support/fake_chat_repository.dart';
import '../../support/fake_open_play_repository.dart';
import '../../support/fake_venue_repository.dart';

void main() {
  final now = DateTime(2026, 11, 11, 10, 0);
  DateTime after(Duration d) => now.add(d).toUtc();

  late FakeOpenPlayRepository games;
  late FakeChatRepository chats;
  late FakeVenueRepository venues;
  List<SportPick> mySports = const [SportPick('badminton', SkillLevel.advanced)];
  List<Conversation> matches = [];
  Object? conversationsError;

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    double width = 390,
    double height = 844,
    double text = 1,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(
      overrides: [
        openPlayRepositoryProvider.overrideWithValue(games),
        venueRepositoryProvider.overrideWithValue(venues),
        chatRepositoryProvider.overrideWithValue(chats),
        chatStoreProvider.overrideWithValue(MemoryChatStore()),
        currentUserIdProvider.overrideWithValue('me'),
        nowProvider.overrideWith((ref) => Stream.value(now)),
        mySportsProvider.overrideWith((ref) async => mySports),
        myProfileProvider.overrideWith(
          (ref) async => const Profile(id: 'me', username: 'ana', displayName: 'Ana Android'),
        ),
        conversationsProvider.overrideWith((ref) async {
          if (conversationsError != null) throw conversationsError!;
          return matches;
        }),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MediaQuery(
          data: MediaQueryData(size: Size(width, height), textScaler: TextScaler.linear(text)),
          child: MaterialApp(
            theme: buildTheme(),
            home: const Scaffold(body: DashboardTab()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Conversation match(String id, String name) =>
      Conversation(otherId: id, username: 'u_$id', displayName: name, matchedAt: now.toUtc());

  setUp(() {
    games = FakeOpenPlayRepository(
      games: [
        game('mine', title: 'Evening doubles', joined: true, startsAt: after(const Duration(hours: 3))),
        game('bad', title: 'Sunday smash', startsAt: after(const Duration(days: 2))),
        game(
          'run',
          title: 'Easy run',
          sportSlug: 'running',
          sportName: 'Running',
          startsAt: after(const Duration(days: 1)),
        ),
        game('full', title: 'Packed court', players: 4, maxPlayers: 4, startsAt: after(const Duration(days: 1))),
      ],
    );
    chats = FakeChatRepository();
    venues = FakeVenueRepository(venues: [venue('harborfield', name: 'Harborfield Sports Complex')]);
    mySports = const [SportPick('badminton', SkillLevel.advanced)];
    matches = [match('u1', 'Rani'), match('u2', 'Dimas')];
    conversationsError = null;
  });

  testWidgets('shows the venues under the games', (tester) async {
    await pump(tester, height: 1400);

    expect(find.text('Venue Pilihan'), findsOneWidget);
    expect(find.text('Harborfield Sports Complex'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const Key('venue-harborfield'))).dy,
      greaterThan(tester.getTopLeft(find.byKey(const Key('rec-mine'))).dy),
    );
  });

  testWidgets('greets me by my first name, in the app\'s own words', (tester) async {
    await pump(tester);

    expect(find.text('Hi, Ana \u{1F44B}'), findsOneWidget);
    expect(find.text('Siap bergerak hari ini?'), findsOneWidget);
  });

  group('the two ways in', () {
    testWidgets('Cari Sesi Terbuka goes to Open Play, the chat button to Chat', (tester) async {
      final container = await pump(tester);

      await tester.tap(find.byKey(const Key('dash-find-game')));
      expect(container.read(homeTabProvider), AppTab.openPlay);

      await tester.tap(find.byKey(const Key('dash-chat')));
      expect(container.read(homeTabProvider), AppTab.chat);
    });

    testWidgets('Pesan Lapangan and the bell say they are not there yet', (tester) async {
      await pump(tester);

      await tester.tap(find.byKey(const Key('dash-venues')));
      await tester.pump();
      expect(find.text('Pesan lapangan segera hadir.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('dash-bell')));
      await tester.pump();
      expect(find.text('Belum ada notifikasi.'), findsOneWidget);
    });

    testWidgets('the chat button shows a dot when I have matches', (tester) async {
      await pump(tester);
      expect(find.byKey(const Key('dash-chat-dot')), findsOneWidget);
    });

    testWidgets('and no dot when I have none', (tester) async {
      matches = [];
      await pump(tester);
      expect(find.byKey(const Key('dash-chat-dot')), findsNothing);
    });
  });

  group('recommended', () {
    testWidgets('lists open games, mine and my sports first, and none that are full', (tester) async {
      await pump(tester);

      expect(find.byKey(const Key('rec-bad')), findsOneWidget);
      expect(find.byKey(const Key('rec-run')), findsOneWidget);
      expect(find.byKey(const Key('rec-mine')), findsOneWidget);
      expect(find.byKey(const Key('rec-full')), findsNothing);

      // badminton (my sport) is before running even though running starts earlier
      final bad = tester.getTopLeft(find.byKey(const Key('rec-bad'))).dx;
      final run = tester.getTopLeft(find.byKey(const Key('rec-run'))).dx;
      expect(bad, lessThan(run));
    });

    testWidgets('a card says when, where and how many, in the app\'s own format', (tester) async {
      await pump(tester);

      // 2026-11-11 10:00 local + 2 days = Friday 13 Nov, 10.00
      expect(find.text('Jumat, 13 Nov \u2022 10.00'), findsOneWidget);
      expect(find.text('OPEN'), findsWidgets);
      expect(find.text('Sunday smash'), findsOneWidget);
    });

    testWidgets('each card offers what I can do: Manage, Joined or Join', (tester) async {
      games.games = [
        game('hosted', hostId: 'me', joined: true, startsAt: after(const Duration(days: 1))),
        game('in', joined: true, startsAt: after(const Duration(days: 2))),
        game('open', startsAt: after(const Duration(days: 3))),
      ];
      await pump(tester);

      expect(find.descendant(of: find.byKey(const Key('rec-hosted')), matching: find.text('Manage')), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const Key('rec-in')), matching: find.text('Joined \u2713')),
        findsOneWidget,
      );
      expect(find.descendant(of: find.byKey(const Key('rec-open')), matching: find.text('Join')), findsOneWidget);
    });

    testWidgets('joining from here turns the button into Joined', (tester) async {
      games.games = [game('bad', title: 'Sunday smash', startsAt: after(const Duration(hours: 1)))];
      await pump(tester);

      await tester.tap(find.byKey(const Key('rec-join-bad')));
      await tester.pumpAndSettle();

      expect(games.joinCalls, ['bad']);
      expect(
        find.descendant(of: find.byKey(const Key('rec-bad')), matching: find.text('Joined \u2713')),
        findsOneWidget,
      );
    });

    testWidgets('tapping a card opens its page', (tester) async {
      await pump(tester);
      await tester.ensureVisible(find.byKey(const Key('rec-bad')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('rec-bad')));
      await tester.pumpAndSettle();

      expect(find.byType(OpenPlayDetailPage), findsOneWidget);
    });

    testWidgets('Lihat semua goes to Open Play', (tester) async {
      final container = await pump(tester);
      await tester.tap(find.byKey(const Key('dash-see-all-games')));
      expect(container.read(homeTabProvider), AppTab.openPlay);
    });

    testWidgets('says so when there is nothing to join', (tester) async {
      games.games = [];
      await pump(tester);

      expect(find.text('Belum ada sesi terbuka di kotamu.'), findsOneWidget);
    });

    testWidgets('a list that cannot be loaded says so, and Coba lagi recovers', (tester) async {
      games.fetchError = StateError('offline');
      await pump(tester);
      expect(find.text('Tidak bisa memuat sesi.'), findsOneWidget);

      games.fetchError = null;
      await tester.tap(find.byKey(const Key('dash-games-retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('rec-bad')), findsOneWidget);
    });

    testWidgets('large text does not break the cards: text is held to 130%', (tester) async {
      await pump(tester, text: 2);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('rec-bad')), findsOneWidget);
    });
  });

  group('on a wide screen', () {
    test('a tablet is wide and a phone is not', () {
      expect(isWide(390), isFalse);
      expect(isWide(699), isFalse);
      expect(isWide(700), isTrue);
      expect(isWide(1280), isTrue);
    });

    testWidgets('the games lie in a grid, side by side, all inside the screen', (tester) async {
      await pump(tester, width: 1000, height: 900);

      final bad = tester.getRect(find.byKey(const Key('rec-bad')));
      final run = tester.getRect(find.byKey(const Key('rec-run')));
      final mine = tester.getRect(find.byKey(const Key('rec-mine')));
      // Three columns at this width: one row, no sideways scrolling.
      expect({bad.top, run.top, mine.top}, hasLength(1));
      for (final rect in [bad, run, mine]) {
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(1000));
      }
      expect(find.byType(SingleChildScrollView), findsNothing);
    });

    testWidgets('the page stays centred and no wider than a comfortable reading width', (tester) async {
      await pump(tester, width: 1400, height: 900);

      final first = tester.getRect(find.byKey(const Key('rec-mine')));
      final last = tester.getRect(find.byKey(const Key('rec-run')));
      expect(first.left, greaterThan(100));
      expect(1400 - last.right, closeTo(first.left, 2));
    });

    testWidgets('a phone keeps its sideways row', (tester) async {
      await pump(tester, width: 390, height: 844);
      expect(find.byType(SingleChildScrollView), findsWidgets);
    });
  });
}
