import 'dart:math';

import 'package:flutter/material.dart';

import '../box_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'leaderboard_screen.dart';

class ResultScreen extends StatefulWidget {
  final BoxService box;
  const ResultScreen(this.box, {super.key});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  // Frozen when the screen opens, so a later reset does not change the result.
  late final BoxStatus result = widget.box.status;
  String saved = '';

  List<Score> get mine =>
      widget.box.scores.where((s) => s.player == result.player).toList();

  /// Wins and best time come from the leaderboard, so writing them twice is safe.
  void syncStats() {
    final list = mine;
    if (list.isEmpty) return;
    final best = list.map((s) => s.seconds).reduce(min);
    final key = '${list.length}/$best';
    if (key == saved) return;
    saved = key;
    widget.box.savePlayerStats(result.player, list.length, best);
  }

  @override
  Widget build(BuildContext context) {
    final box = widget.box;
    return ListenableBuilder(
      listenable: box,
      builder: (context, _) {
        final won = result.state == 'won';
        final list = won ? mine : const <Score>[];
        // This player's newest entry is the round that just ended.
        final score = list.isEmpty
            ? null
            : list.reduce((a, b) => a.at >= b.at ? a : b);
        if (won) syncStats();
        final seconds = score?.seconds ??
            max(0, box.settings.roundSeconds - result.timeLeft);
        final rank = score == null
            ? null
            : 1 + box.scores.where((s) => s.seconds < score.seconds).length;
        return ArcadeScaffold(
          overlay: won ? const Confetti() : null,
          children: [
            Text(won ? 'UNLOCKED!' : 'GAME\nOVER',
                textAlign: TextAlign.center,
                style: pixel(28, won ? green : red)),
            const SizedBox(height: 16),
            Icon(won ? Icons.lock_open : Icons.lock,
                size: 90, color: won ? green : red),
            Panel(
              child: Column(children: [
                Text(result.player, style: pixel(13, cyan)),
                const SizedBox(height: 12),
                Text('Time used: ${clock(seconds)}'),
                Text('Lives left: ${result.lives}'),
                if (rank != null) Text('Rank: #$rank'),
              ]),
            ),
            ArcadeButton('PLAY AGAIN',
                onPressed: () =>
                    Navigator.popUntil(context, (r) => r.isFirst)),
            ArcadeButton('LEADERBOARD',
                color: yellow,
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => LeaderboardScreen(box)))),
          ],
        );
      },
    );
  }
}
