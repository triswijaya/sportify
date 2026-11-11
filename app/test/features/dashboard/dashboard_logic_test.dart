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

    test('the line below it changes with the time of day', () {
      expect(greetingLine(DateTime(2026, 11, 11, 6)), 'Ready to move this morning?');
      expect(greetingLine(DateTime(2026, 11, 11, 13)), 'Ready to move this afternoon?');
      expect(greetingLine(DateTime(2026, 11, 11, 19)), 'Ready to move tonight?');
      expect(greetingLine(DateTime(2026, 11, 11, 2)), 'Up late? Plan tomorrow\'s game.');
    });
  });

  group('nextGame', () {
    test('is the soonest game I am in that has not started', () {
      final games = [
        game('far', joined: true, startsAt: at(const Duration(days: 3))),
        game('soon', joined: true, startsAt: at(const Duration(hours: 5))),
        game('not-mine', joined: false, startsAt: at(const Duration(hours: 1))),
        game('started', joined: true, startsAt: at(const Duration(hours: -1))),
      ];
      expect(nextGame(games, now)?.id, 'soon');
    });

    test('is nothing when I am in no upcoming game', () {
      expect(nextGame([game('a', startsAt: at(const Duration(hours: 1)))], now), isNull);
      expect(nextGame(const [], now), isNull);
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

      expect(result.map((g) => g.id), ['bad-soon', 'bad-late', 'run-late']);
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

  group('startsIn', () {
    String label(Duration after) => startsIn(now.add(after), now);

    test('says minutes when it is close', () {
      expect(label(const Duration(minutes: 20)), 'in 20 min');
      expect(label(const Duration(minutes: 1)), 'in 1 min');
    });

    test('says hours for the rest of the day', () {
      expect(label(const Duration(hours: 3)), 'in 3 h');
    });

    test('says tomorrow with the time', () {
      expect(startsIn(DateTime(2026, 11, 12, 18, 30), now), 'Tomorrow, 18:30');
    });

    test('says the date for anything further', () {
      expect(startsIn(DateTime(2026, 11, 14, 9, 5), now), 'Sat 14 Nov, 09:05');
    });

    test('later today, past an hour, says today with the time', () {
      expect(startsIn(DateTime(2026, 11, 11, 20, 0), now), 'in 10 h');
    });

    test('something already started is just now', () {
      expect(label(const Duration(minutes: -5)), 'Started');
    });
  });
}
