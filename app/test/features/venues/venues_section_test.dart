import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/venues/data/venue.dart';
import 'package:sportify/features/venues/data/venue_repository.dart';
import 'package:sportify/features/venues/ui/venues_section.dart';

import '../../support/fake_venue_repository.dart';

void main() {
  late FakeVenueRepository repo;

  Future<void> pump(WidgetTester tester, {double width = 390, bool settle = true}) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [venueRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          home: Scaffold(body: ListView(children: const [VenuesSection()])),
        ),
      ),
    );
    if (settle) await tester.pumpAndSettle();
  }

  setUp(() {
    repo = FakeVenueRepository(
      venues: [
        venue('harborfield', name: 'Harborfield Sports Complex', area: 'Downtown', rating: 4.8, reviews: 4),
        venue('riverside', name: 'Riverside Basketball Court', area: 'Gatot Subroto', rating: 4.6, reviews: 1),
        venue('bsd-sports-center', name: 'BSD Sports Center', area: 'BSD City', rating: 4.5, reviews: 2),
      ],
    );
  });

  testWidgets('each card shows the name, area, rating, reviews and opening hours', (tester) async {
    await pump(tester);

    expect(find.text('Harborfield Sports Complex'), findsOneWidget);
    expect(find.text('Downtown'), findsOneWidget);
    expect(find.text('4.8'), findsOneWidget);
    expect(find.text(' (4 ulasan)'), findsOneWidget);
    expect(find.text(' (1 ulasan)'), findsOneWidget);
    expect(find.text('07:00 - 22:00'), findsWidgets);
  });

  testWidgets('a card is read as one thing by a screen reader', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);

    expect(
      find.bySemanticsLabel(
        RegExp(r'^Harborfield Sports Complex, Downtown\. Rating 4\.8 dari 4 ulasan\. Buka 07:00 - 22:00'),
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('on a phone they sit in a row that moves sideways', (tester) async {
    await pump(tester);

    expect(find.byKey(const Key('dash-venues-row')), findsOneWidget);
    final first = tester.getTopLeft(find.byKey(const Key('venue-harborfield')));
    final second = tester.getTopLeft(find.byKey(const Key('venue-riverside')));
    expect(second.dy, first.dy);
    expect(second.dx, greaterThan(first.dx));
  });

  testWidgets('where there is room they sit in a grid, and nothing moves sideways', (tester) async {
    await pump(tester, width: 1000);

    expect(find.byKey(const Key('dash-venues-row')), findsNothing);
    final first = tester.getRect(find.byKey(const Key('venue-harborfield')));
    final second = tester.getRect(find.byKey(const Key('venue-riverside')));
    final third = tester.getRect(find.byKey(const Key('venue-bsd-sports-center')));
    expect(second.top, first.top);
    expect(third.top, first.top, reason: 'three columns at this width');
    expect(third.right, lessThanOrEqualTo(1000));
  });

  testWidgets('while they load a grey block holds the place', (tester) async {
    final hold = Completer<void>();
    repo = _Slow(hold.future, repo.venues);
    await pump(tester, settle: false);

    expect(find.byKey(const Key('venue-harborfield')), findsNothing);
    expect(find.byType(Container), findsWidgets);

    hold.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('venue-harborfield')), findsOneWidget);
  });

  testWidgets('no venues shows nothing at all', (tester) async {
    repo.venues = [];
    await pump(tester);

    expect(find.byType(VenueCard), findsNothing);
    expect(find.textContaining('Tidak bisa'), findsNothing);
  });

  testWidgets('a failure says so and Coba lagi tries again', (tester) async {
    repo.error = StateError('offline');
    await pump(tester);

    expect(find.text('Tidak bisa memuat venue.'), findsOneWidget);
    expect(repo.fetches, 1);

    repo.error = null;
    await tester.tap(find.byKey(const Key('dash-venues-retry')));
    await tester.pumpAndSettle();

    expect(repo.fetches, 2);
    expect(find.text('Tidak bisa memuat venue.'), findsNothing);
    expect(find.byKey(const Key('venue-harborfield')), findsOneWidget);
  });

  testWidgets('a photo that is missing falls back to a plain block instead of breaking the card', (tester) async {
    repo.venues = [venue('no-such-photo', name: 'No Photo Court')];
    await pump(tester);

    expect(find.text('No Photo Court'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// A repository that answers only once [gate] completes.
class _Slow extends FakeVenueRepository {
  _Slow(this.gate, List<Venue> venues) : super(venues: venues);

  final Future<void> gate;

  @override
  Future<List<Venue>> fetchVenues() async {
    await gate;
    return super.fetchVenues();
  }
}
