import 'package:flutter/material.dart';

import '../box_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class LeaderboardScreen extends StatefulWidget {
  final BoxService box;
  const LeaderboardScreen(this.box, {super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  bool today = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.box,
        builder: (context, _) {
          final top = topScores(widget.box.scores, today: today);
          return ArcadeScaffold(
            title: 'LEADERBOARD',
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('Today')),
                  ButtonSegment(value: false, label: Text('All time')),
                ],
                selected: {today},
                onSelectionChanged: (v) => setState(() => today = v.first),
              ),
              const SizedBox(height: 16),
              if (top.isEmpty)
                const Panel(child: Text('No escapes yet. Be the first.'))
              else
                _Podium(top.take(3).toList()),
              for (final (i, s) in top.indexed.skip(3))
                Panel(
                  child: Row(children: [
                    Text('${i + 1}', style: pixel(11, cyan)),
                    const SizedBox(width: 16),
                    Expanded(child: Text(s.player)),
                    Text(clock(s.seconds), style: pixel(11)),
                  ]),
                ),
            ],
          );
        },
      );
}

class _Podium extends StatelessWidget {
  final List<Score> top;
  const _Podium(this.top);

  Widget place(int i, double height, String medal, Color color) {
    if (i >= top.length) return const Expanded(child: SizedBox());
    return Expanded(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(medal, style: const TextStyle(fontSize: 30)),
        Text(top[i].player, overflow: TextOverflow.ellipsis),
        Container(
          height: height,
          margin: const EdgeInsets.all(4),
          alignment: Alignment.center,
          color: color.withValues(alpha: .3),
          child: Text(clock(top[i].seconds), style: pixel(12, color)),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          place(1, 80, '🥈', blue),
          place(0, 120, '🥇', yellow),
          place(2, 55, '🥉', red),
        ]),
      );
}
