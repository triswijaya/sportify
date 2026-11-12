import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/dashboard/data/dashboard_logic.dart';

import '../../support/fake_open_play_repository.dart';

void main() {
  final now = DateTime(2026, 11, 11, 10, 0); // local time

  DateTime at(Duration after) => now.add(after).toUtc();

  group('greeting', () {
    test('uses the first name only', () {
      expect(firstName('Ana Android'), 'Ana');
      expect(firstName('  Budi  '), 'Budi');
      expect(firstName('Madonna'), 'Madonna');
    });

    test('an empty name falls back to something friendly', () {
      expect(firstName(''), 'there');
      expect(firstName('   '), 'there');
    });
  });

  group('recommended', () {
    test('puts games in my sports first, then the soonest, and leaves out what I cannot join', () {
      final games = [
        game('run-late', sportSlug: 'running', sportName: 'Running', startsAt: at(const Duration(days: 4))),
        game('bad-soon', sportSlug: 'badminton', startsAt: at(const Duration(days: 2))),
        game('bad-late', sportSlug: 'badminton', startsAt: at(const Duration(days: 3))),
        game('full', sportSlug: 'badminton', players: 4, maxPlayers: 4, startsAt: at(const Duration(days: 1))),
        game('mine', sportSlug: 'badminton', joined: true, startsAt: at(const Duration(days: 1))),
        game('past', sportSlug: 'badminton', startsAt: at(const Duration(hours: -2))),
      ];

      final result = recommended(games, {'badminton'}, now);

      // A game I am already in stays: the card shows Joined or Manage instead of Join.
      expect(result.map((g) => g.id), ['mine', 'bad-soon', 'bad-late', 'run-late']);
    });

    test('without any sport of mine it is simply the soonest games', () {
      final games = [
        game('b', startsAt: at(const Duration(days: 3))),
        game('a', startsAt: at(const Duration(days: 1))),
      ];
      expect(recommended(games, const {}, now).map((g) => g.id), ['a', 'b']);
    });

    test('is limited, so the dashboard never becomes a long list', () {
      final games = [for (var i = 0; i < 20; i++) game('g$i', startsAt: at(Duration(days: 1, hours: i)))];
      expect(recommended(games, const {}, now), hasLength(8));
      expect(recommended(games, const {}, now, limit: 3), hasLength(3));
    });
  });

  group('formatEvent', () {
    test('writes the weekday, date and time the way the cards do', () {
      expect(formatEvent(DateTime(2026, 6, 20, 7, 30)), 'Sabtu, 20 Jun • 07.30');
      expect(formatEvent(DateTime(2026, 11, 9, 18, 5)), 'Senin, 9 Nov • 18.05');
    });
  });

  group('sampleAvatar', () {
    test('is always one of the eight bundled photos and stable for a game', () {
      for (var i = 0; i < 20; i++) {
        final n = sampleAvatar('game-$i', i);
        expect(n, inInclusiveRange(1, 8));
        expect(sampleAvatar('game-$i', i), n);
      }
    });
  });
}
