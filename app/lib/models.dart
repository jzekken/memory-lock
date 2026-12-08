class BoxStatus {
  final String state; // idle, simon, binary, combo, won, lost
  final int lives;
  final int timeLeft;
  final bool lidClosed;
  final String player;
  final int step; // Simon round or binary question
  final int count; // green presses in the binary stage
  final String leds; // Simon color sequence, or 4 binary bits
  final int pressLeft; // ms the box still waits for a press, 0 = not waiting
  final int lastSeen; // server time in ms

  const BoxStatus({
    this.state = 'idle',
    this.lives = 2,
    this.timeLeft = 180,
    this.lidClosed = true,
    this.player = '',
    this.step = 0,
    this.count = 0,
    this.leds = '',
    this.pressLeft = 0,
    this.lastSeen = 0,
  });

  bool get playing => isPlaying(state);
  bool get finished => state == 'won' || state == 'lost';

  static bool isPlaying(String s) =>
      s == 'simon' || s == 'binary' || s == 'combo';

  factory BoxStatus.fromMap(Map m) => BoxStatus(
        state: '${m['state'] ?? 'idle'}',
        lives: _int(m['lives'], 2),
        timeLeft: _int(m['timeLeft'], 0),
        lidClosed: m['lidClosed'] != false,
        player: '${m['player'] ?? ''}',
        step: _int(m['step'], 0),
        count: _int(m['count'], 0),
        leds: '${m['leds'] ?? ''}',
        pressLeft: _int(m['pressLeft'], 0),
        lastSeen: _int(m['lastSeen'], 0),
      );
}

class BoxSettings {
  final String combo; // 4 digits, 0-3 = red, green, blue, yellow
  final int roundSeconds;
  final int hintPenalty;

  const BoxSettings({
    this.combo = '2031',
    this.roundSeconds = 180,
    this.hintPenalty = 20,
  });

  factory BoxSettings.fromMap(Map m) {
    final c = '${m['combo'] ?? ''}';
    return BoxSettings(
      combo: RegExp(r'^[0-3]{4}$').hasMatch(c) ? c : '2031',
      roundSeconds: _int(m['roundSeconds'], 180),
      hintPenalty: _int(m['hintPenalty'], 20),
    );
  }

  Map<String, Object> toMap() => {
        'combo': combo,
        'roundSeconds': roundSeconds,
        'hintPenalty': hintPenalty,
      };
}

class Score {
  final String player;
  final int seconds;
  final int livesLeft;
  final int at; // ms since epoch, 0 if unknown

  const Score(this.player, this.seconds, this.livesLeft, this.at);

  factory Score.fromMap(Map m) => Score(
        '${m['player'] ?? 'guest'}',
        _int(m['seconds'], 0),
        _int(m['livesLeft'], 0),
        _int(m['at'], 0),
      );
}

class Player {
  final String name;
  final String avatar;
  const Player(this.name, this.avatar);
  String get key => playerKey(name);
}

/// Firebase keys cannot contain . # $ [ ] or /
String playerKey(String name) =>
    name.trim().toLowerCase().replaceAll(RegExp(r'[.#$\[\]/]'), '_');

/// Fastest first; more lives left wins a tie. [today] keeps only today's wins.
List<Score> topScores(List<Score> all, {bool today = false, DateTime? now}) {
  final n = now ?? DateTime.now();
  final midnight = DateTime(n.year, n.month, n.day).millisecondsSinceEpoch;
  final list = all.where((s) => !today || s.at >= midnight).toList()
    ..sort((a, b) => a.seconds != b.seconds
        ? a.seconds.compareTo(b.seconds)
        : b.livesLeft.compareTo(a.livesLeft));
  return list.take(10).toList();
}

String clock(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

int _int(Object? v, int fallback) =>
    v is num ? v.toInt() : int.tryParse('$v') ?? fallback;
