import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/open_play/data/open_play.dart';

import '../../support/fake_open_play_repository.dart';

void main() {
  // Local time, so "today" means the date on the phone.
  final now = DateTime(2026, 11, 14, 10, 30);

  OpenPlay at(DateTime local, {int players = 1, int max = 4, bool joined = false}) =>
      game('g', startsAt: local.toUtc(), players: players, maxPlayers: max, joined: joined);

  group('GameFilter', () {
    test('all keeps everything', () {
      expect(GameFilter.all.matches(at(DateTime(2026, 12, 1)), now), isTrue);
    });

    test('open keeps games with room, full keeps the others', () {
      final room = at(DateTime(2026, 11, 20), players: 3);
      final packed = at(DateTime(2026, 11, 20), players: 4);

      expect(GameFilter.open.matches(room, now), isTrue);
      expect(GameFilter.open.matches(packed, now), isFalse);
      expect(GameFilter.full.matches(room, now), isFalse);
      expect(GameFilter.full.matches(packed, now), isTrue);
    });

    test('today is the same calendar day on the phone, not the next 24 hours', () {
      expect(GameFilter.today.matches(at(DateTime(2026, 11, 14, 23, 59)), now), isTrue);
      expect(GameFilter.today.matches(at(DateTime(2026, 11, 14, 10, 31)), now), isTrue);
      expect(GameFilter.today.matches(at(DateTime(2026, 11, 15, 0, 0)), now), isFalse);
      expect(GameFilter.today.matches(at(DateTime(2026, 11, 13, 23, 59)), now), isFalse);
    });

    test('my games keeps the ones I am in, hosting included', () {
      expect(GameFilter.mine.matches(at(DateTime(2026, 11, 20), joined: true), now), isTrue);
      expect(GameFilter.mine.matches(at(DateTime(2026, 11, 20)), now), isFalse);
    });
  });

  group('search', () {
    final g = game('g', title: 'Evening doubles', sportName: 'Badminton');

    test('an empty search keeps everything', () {
      expect(g.matchesSearch(''), isTrue);
      expect(g.matchesSearch('   '), isTrue);
    });

    test('looks in the title, venue, sport and host, ignoring case', () {
      expect(g.matchesSearch('DOUBLES'), isTrue);
      expect(g.matchesSearch('senayan'), isTrue); // venue
      expect(g.matchesSearch('badmin'), isTrue); // sport
      expect(g.matchesSearch('rani'), isTrue); // host
      expect(g.matchesSearch('football'), isFalse);
    });

    test('every word has to match, in any order', () {
      expect(g.matchesSearch('senayan evening'), isTrue);
      expect(g.matchesSearch('evening football'), isFalse);
    });
  });
}
