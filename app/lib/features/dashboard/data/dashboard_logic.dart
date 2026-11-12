import '../../open_play/data/open_play.dart';

/// The first word of a display name, for "Hi, Ana". Someone with no name gets "there".
String firstName(String displayName) {
  final first = displayName.trim().split(RegExp(r'\s+')).first;
  return first.isEmpty ? 'there' : first;
}

/// Games worth showing on the dashboard: not started, and either still open or one I am already in.
/// Games in one of [mySports] come first, then the soonest. At most [limit], so it stays a glance, not a list.
List<OpenPlay> recommended(List<OpenPlay> games, Set<String> mySports, DateTime now, {int limit = 8}) {
  final open = [
    for (final g in games)
      if ((g.joined || !g.isFull) && g.startsAt.toLocal().isAfter(now)) g,
  ];
  open.sort((a, b) {
    final mineFirst = (mySports.contains(a.sportSlug) ? 0 : 1).compareTo(mySports.contains(b.sportSlug) ? 0 : 1);
    return mineFirst != 0 ? mineFirst : a.startsAt.compareTo(b.startsAt);
  });
  return open.take(limit).toList();
}

const _days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

/// A game's time as the cards show it: "Sabtu, 20 Jun \u2022 07.30". [at] is local time.
String formatEvent(DateTime at) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${_days[at.weekday - 1]}, ${at.day} ${_months[at.month - 1]} \u2022 ${two(at.hour)}.${two(at.minute)}';
}

/// Which of the bundled sample photos stands in for a player, by game and position. Real photos are not
/// stored per participant yet.
int sampleAvatar(String gameId, int index) => (gameId.hashCode.abs() + index) % 8 + 1;
