import '../../open_play/data/open_play.dart';

/// The first word of a display name, for "Hi, Ana". Someone with no name gets "there".
String firstName(String displayName) {
  final first = displayName.trim().split(RegExp(r'\s+')).first;
  return first.isEmpty ? 'there' : first;
}

/// The line under the greeting. [now] is local time.
String greetingLine(DateTime now) => switch (now.hour) {
  >= 5 && < 12 => 'Ready to move this morning?',
  >= 12 && < 17 => 'Ready to move this afternoon?',
  >= 17 && < 22 => 'Ready to move tonight?',
  _ => "Up late? Plan tomorrow's game.",
};

/// The soonest game I am in (hosting included) that has not started. [now] is local time.
OpenPlay? nextGame(List<OpenPlay> games, DateTime now) {
  final mine = [
    for (final g in games)
      if (g.joined && g.startsAt.toLocal().isAfter(now)) g,
  ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  return mine.firstOrNull;
}

/// Games I could still join: not full, not mine, not started. Games in one of [mySports] come first,
/// then the soonest. At most [limit], so the dashboard stays a glance, not a list.
List<OpenPlay> recommended(List<OpenPlay> games, Set<String> mySports, DateTime now, {int limit = 8}) {
  final open = [
    for (final g in games)
      if (!g.joined && !g.isFull && g.startsAt.toLocal().isAfter(now)) g,
  ];
  open.sort((a, b) {
    final mineFirst = (mySports.contains(a.sportSlug) ? 0 : 1).compareTo(mySports.contains(b.sportSlug) ? 0 : 1);
    return mineFirst != 0 ? mineFirst : a.startsAt.compareTo(b.startsAt);
  });
  return open.take(limit).toList();
}

/// When a game starts, for a person: "in 20 min", "in 3 h", "Tomorrow, 18:30", then the date.
/// Both times are local.
String startsIn(DateTime startsAt, DateTime now) {
  final difference = startsAt.difference(now);
  if (difference.isNegative) return 'Started';
  if (difference.inMinutes < 60) return 'in ${difference.inMinutes < 1 ? 1 : difference.inMinutes} min';

  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(startsAt.year, startsAt.month, startsAt.day);
  switch (day.difference(today).inDays) {
    case 0:
      return 'in ${difference.inHours} h';
    case 1:
      String two(int n) => n.toString().padLeft(2, '0');
      return 'Tomorrow, ${two(startsAt.hour)}:${two(startsAt.minute)}';
    default:
      return formatStart(startsAt);
  }
}
