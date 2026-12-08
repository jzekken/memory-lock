import 'dart:async';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

import 'config.dart';
import 'models.dart';

/// Shared game state. Screens listen to this and never talk to Firebase directly.
abstract class BoxService extends ChangeNotifier {
  BoxStatus status = const BoxStatus();
  BoxSettings settings = const BoxSettings();
  List<Score> scores = [];
  List<Player> players = [];

  /// Hints bought this round, per stage. Kept here so leaving the Hint Shop
  /// does not forget them.
  final hintsBought = <String, int>{};
  DateTime statusAt = DateTime.now();

  bool get online;

  /// The countdown, smoothed between the box's updates (every 2 s).
  int get timeLeft {
    if (!status.playing || !online) return status.timeLeft;
    final since = DateTime.now().difference(statusAt).inSeconds.clamp(0, 3);
    return max(0, status.timeLeft - since);
  }

  /// Whole seconds left for the current press, or null when the box is not
  /// waiting for one. Rounded down, so it never shows more time than the box has.
  int? get pressSecondsLeft {
    if (!status.playing || !online || status.pressLeft <= 0) return null;
    final ms = status.pressLeft -
        DateTime.now().difference(statusAt).inMilliseconds;
    return max(0, ms ~/ 1000);
  }

  /// Signs in a dev account for the Game Master panel.
  /// Returns an error message, or null when it worked.
  Future<String?> devSignIn(String email, String password);
  Future<void> devSignOut();

  Future<void> send(String action, {String? player});
  Future<void> saveSettings(BoxSettings s);
  Future<void> addPlayer(Player p);
  Future<void> savePlayerStats(String name, int wins, int best);

  void setStatus(BoxStatus s) {
    if (s.playing && !status.playing) hintsBought.clear(); // new round
    status = s;
    statusAt = DateTime.now();
    notifyListeners();
  }
}

class FirebaseBoxService extends BoxService {
  late final DatabaseReference _root;
  int _offset = 0;

  // The dev account uses a second connection, so players stay anonymous.
  FirebaseApp? _devApp;
  DatabaseReference? _dev;

  static const _options = FirebaseOptions(
    apiKey: AppConfig.apiKey,
    appId: AppConfig.appId,
    messagingSenderId: AppConfig.messagingSenderId,
    projectId: AppConfig.projectId,
    authDomain: AppConfig.authDomain,
    databaseURL: AppConfig.databaseUrl,
  );

  static Future<FirebaseBoxService> connect() async {
    final app = await Firebase.initializeApp(options: _options);
    await FirebaseAuth.instanceFor(app: app).signInAnonymously();
    final s = FirebaseBoxService();
    s._root = FirebaseDatabase.instanceFor(app: app).ref();
    s._listen();
    return s;
  }

  void _listen() {
    _watch('.info/serverTimeOffset', (v) => _offset = v is num ? v.toInt() : 0);
    _watch('box/status', (v) => setStatus(BoxStatus.fromMap(_map(v))));
    // The combo is private, so it only arrives when a dev signs in.
    _watch('box/settings', (v) {
      settings =
          BoxSettings.fromMap({..._map(v), 'combo': settings.combo});
    });
    _watch('leaderboard', (v) {
      scores = [for (final e in _map(v).values) Score.fromMap(_map(e))];
    });
    _watch('players', (v) {
      players = [
        for (final e in _map(v).values)
          Player('${_map(e)['name'] ?? '?'}', '${_map(e)['avatar'] ?? 'fox'}')
      ]..sort((a, b) => a.name.compareTo(b.name));
    });
    // Re-check "online" even when nothing changes.
    Timer.periodic(const Duration(seconds: 2), (_) => notifyListeners());
  }

  void _watch(String path, void Function(Object?) apply) {
    _root.child(path).onValue.listen((e) {
      apply(e.snapshot.value);
      notifyListeners();
    }, onError: (Object e) => debugPrint('Firebase $path: $e'));
  }

  static Map _map(Object? v) => v is Map ? v : const {};

  /// The box writes lastSeen every 2 s, but pauses while it plays a sequence.
  @override
  bool get online =>
      status.lastSeen > 0 &&
      DateTime.now().millisecondsSinceEpoch + _offset - status.lastSeen < 12000;

  @override
  Future<String?> devSignIn(String email, String password) async {
    try {
      final app = _devApp ??=
          await Firebase.initializeApp(name: 'dev', options: _options);
      final login = await FirebaseAuth.instanceFor(app: app)
          .signInWithEmailAndPassword(email: email, password: password);
      final db = FirebaseDatabase.instanceFor(app: app).ref();
      final admin = await db.child('admins/${login.user!.uid}').get();
      if (admin.value != true) {
        await devSignOut();
        return 'This is not a dev account.';
      }
      final combo = (await db.child('box/secret/combo').get()).value;
      settings =
          BoxSettings.fromMap({...settings.toMap(), 'combo': combo});
      _dev = db;
      notifyListeners();
      return null;
    } on FirebaseException catch (e) {
      return e.message ?? e.code;
    }
  }

  @override
  Future<void> devSignOut() async {
    _dev = null;
    final app = _devApp;
    if (app != null) await FirebaseAuth.instanceFor(app: app).signOut();
  }

  /// Unlock and reset are only accepted from a signed-in dev.
  @override
  Future<void> send(String action, {String? player}) {
    final devOnly = action == 'unlock' || action == 'reset';
    return (devOnly ? _dev ?? _root : _root)
        .child('box/command')
        .update({'action': action, 'player': ?player});
  }

  @override
  Future<void> saveSettings(BoxSettings s) async {
    await (_dev ?? _root).child('box').update({
      'secret/combo': s.combo,
      'settings/roundSeconds': s.roundSeconds,
      'settings/hintPenalty': s.hintPenalty,
    });
    settings = s;
    notifyListeners();
  }

  @override
  Future<void> addPlayer(Player p) => _root
      .child('players/${p.key}')
      .update({'name': p.name, 'avatar': p.avatar});

  @override
  Future<void> savePlayerStats(String name, int wins, int best) => _root
      .child('players/${playerKey(name)}')
      .update({'name': name, 'wins': wins, 'best': best});
}

/// A pretend box so the app can be tried (and demoed) without hardware.
class DemoBoxService extends BoxService {
  Timer? _tick;
  int _seconds = 0;

  DemoBoxService() {
    players = [const Player('Ana', 'fox'), const Player('Ben', 'robot')];
    final now = DateTime.now().millisecondsSinceEpoch;
    scores = [
      Score('Ana', 142, 2, now),
      Score('Ben', 156, 1, now),
      Score('Cara', 171, 1, now - 3 * 86400000),
    ];
  }

  @override
  bool get online => true;

  /// The pretend box has no accounts, so any login works.
  @override
  Future<String?> devSignIn(String email, String password) async => null;

  @override
  Future<void> devSignOut() async {}

  @override
  Future<void> send(String action, {String? player}) async {
    switch (action) {
      case 'start':
        if (status.playing) return;
        _seconds = 0;
        _set('simon', 2, settings.roundSeconds, player ?? 'guest');
        _tick?.cancel();
        _tick = Timer.periodic(const Duration(seconds: 1), (_) => _advance());
      case 'hint':
        if (!status.playing) return;
        _set(status.state, status.lives,
            max(0, status.timeLeft - settings.hintPenalty), status.player);
      case 'quit':
        if (!status.playing) return;
        _tick?.cancel();
        _set('lost', 0, status.timeLeft, status.player);
      case 'unlock':
      case 'reset':
        _tick?.cancel();
        _set('idle', 2, settings.roundSeconds, status.player,
            lidClosed: action == 'reset');
    }
  }

  /// Moves one stage every 12 seconds, and loses a life once in stage 2.
  void _advance() {
    _seconds++;
    final left = max(0, status.timeLeft - 1);
    var state = status.state;
    var lives = status.lives;
    if (_seconds == 12) state = 'binary';
    if (_seconds == 18) lives--;
    if (_seconds == 24) state = 'combo';
    if (_seconds >= 36) state = 'won';
    if (left == 0 || lives <= 0) {
      state = 'lost';
      lives = 0;
    }
    if (state == 'won') {
      scores = [
        ...scores,
        Score(status.player, settings.roundSeconds - left, lives,
            DateTime.now().millisecondsSinceEpoch)
      ];
    }
    if (state == 'won' || state == 'lost') _tick?.cancel();
    _set(state, lives, left, status.player, lidClosed: state != 'won');
  }

  void _set(String state, int lives, int left, String player,
      {bool lidClosed = true}) {
    var leds = '';
    var step = 0;
    if (state == 'simon') {
      step = min(5, _seconds ~/ 3 + 1);
      leds = '20311'.substring(0, step);
    } else if (state == 'binary') {
      step = ((_seconds - 12) ~/ 4 + 1).clamp(1, 3);
      leds = const ['0101', '0011', '1001'][step - 1];
    }
    setStatus(BoxStatus(
        state: state,
        lives: lives,
        timeLeft: left,
        lidClosed: lidClosed,
        player: player,
        step: step,
        count: state == 'binary' ? (_seconds - 12) % 4 : 0,
        leds: leds));
  }

  @override
  Future<void> saveSettings(BoxSettings s) async {
    settings = s;
    if (status.state == 'idle') {
      _set('idle', status.lives, s.roundSeconds, status.player);
    } else {
      notifyListeners();
    }
  }

  @override
  Future<void> addPlayer(Player p) async {
    players = [...players.where((x) => x.key != p.key), p];
    notifyListeners();
  }

  @override
  Future<void> savePlayerStats(String name, int wins, int best) async {}

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}
