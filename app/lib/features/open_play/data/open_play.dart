/// A game open for others to join. [players] counts the host.
class OpenPlay {
  const OpenPlay({
    required this.id,
    required this.hostId,
    required this.hostName,
    required this.sportSlug,
    required this.sportName,
    required this.title,
    required this.startsAt,
    required this.venueName,
    required this.maxPlayers,
    required this.players,
    required this.joined,
  });

  /// One row of `open_plays_upcoming`.
  factory OpenPlay.fromJson(Map<String, dynamic> json) => OpenPlay(
    id: json['id'] as String,
    hostId: json['host_id'] as String,
    hostName: json['host_name'] as String,
    sportSlug: json['sport_slug'] as String,
    sportName: json['sport_name'] as String,
    title: json['title'] as String,
    startsAt: DateTime.parse(json['starts_at'] as String).toUtc(),
    venueName: json['venue_name'] as String,
    maxPlayers: json['max_players'] as int,
    players: json['players'] as int,
    joined: json['joined'] as bool,
  );

  final String id;
  final String hostId;
  final String hostName;
  final String sportSlug;
  final String sportName;
  final String title;
  final DateTime startsAt;
  final String venueName;
  final int maxPlayers;
  final int players;

  /// Whether the signed-in user is in the game (the host always is).
  final bool joined;

  bool get isFull => players >= maxPlayers;

  /// Every word of [query] appears in the title, venue, sport or host name, in any order
  /// and ignoring case. An empty query matches everything.
  bool matchesSearch(String query) {
    final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final text = '$title $venueName $sportName $hostName'.toLowerCase();
    return words.every(text.contains);
  }

  OpenPlay copyWith({
    int? players,
    bool? joined,
    String? title,
    DateTime? startsAt,
    String? venueName,
    int? maxPlayers,
  }) => OpenPlay(
    id: id,
    hostId: hostId,
    hostName: hostName,
    sportSlug: sportSlug,
    sportName: sportName,
    title: title ?? this.title,
    startsAt: startsAt ?? this.startsAt,
    venueName: venueName ?? this.venueName,
    maxPlayers: maxPlayers ?? this.maxPlayers,
    players: players ?? this.players,
    joined: joined ?? this.joined,
  );
}

/// The chips above the list. They narrow what was loaded; only My Games asks the server, because the server
/// sends the 50 nearest games and one of mine can be further off than that. (The sport filter asks the server too.)
enum GameFilter {
  all('All'),
  open('Open'),
  full('Full'),
  today('Today'),
  mine('My Games');

  const GameFilter(this.label);

  final String label;

  /// [now] is local time: "today" is the calendar day on the phone.
  bool matches(OpenPlay game, DateTime now) => switch (this) {
    GameFilter.all => true,
    GameFilter.open => !game.isFull,
    GameFilter.full => game.isFull,
    GameFilter.today => _sameDay(game.startsAt.toLocal(), now),
    GameFilter.mine => game.joined,
  };
}

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "Sat 14 Nov, 18:05". Pass a local time.
String formatStart(DateTime local) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${_weekdays[local.weekday - 1]} ${local.day} ${_months[local.month - 1]}, ${two(local.hour)}:${two(local.minute)}';
}

/// Someone in a game, as listed on its page.
class Participant {
  const Participant({required this.id, required this.displayName, required this.username});

  /// One row of `open_play_participants` with its profile embedded.
  factory Participant.fromJson(Map<String, dynamic> json) {
    final profile = json['profiles'] as Map<String, dynamic>;
    return Participant(
      id: profile['id'] as String,
      displayName: profile['display_name'] as String,
      username: profile['username'] as String,
    );
  }

  final String id;
  final String displayName;
  final String username;
}
