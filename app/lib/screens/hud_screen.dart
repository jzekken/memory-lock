import 'dart:async';

import 'package:flutter/material.dart';

import '../box_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'hint_screen.dart';
import 'how_to_play_screen.dart';

const stages = {
  'simon': 'SIMON SAYS',
  'binary': 'BINARY CODE',
  'combo': 'SECRET COMBO',
};

/// How long the box waits for each press (see readButton in src/main.cpp).
const pressLimits = {
  'simon': '5 seconds for each press',
  'binary': '15 seconds between presses',
  'combo': '10 seconds for each press',
};

class HudScreen extends StatefulWidget {
  final BoxService box;
  const HudScreen(this.box, {super.key});

  @override
  State<HudScreen> createState() => _HudScreenState();
}

class _HudScreenState extends State<HudScreen> {
  late final Timer timer;
  String shown = '';
  int frame = 0;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(milliseconds: 300), (_) {
      final s = widget.box.status;
      final key = '${s.state}:${s.leds}';
      setState(() {
        frame = key == shown ? frame + 1 : 0;
        shown = key;
      });
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  /// Asks first, so a round is not ended by accident.
  Future<void> confirmQuit() async {
    final quit = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('Quit this round?'),
              content: const Text(
                  'The round ends as Game Over and no score is saved.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Stay')),
                FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: red),
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Quit round')),
              ],
            ));
    if (quit != true) return;
    try {
      await widget.box.send('quit');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not quit. Check the connection.')));
      }
    }
  }

  /// Which lamp is lit: Simon replays the sequence once, binary holds its bits.
  bool lit(int i) {
    final s = widget.box.status;
    if (s.state == 'binary') return s.leds.length == 4 && s.leds[i] == '1';
    if (s.state != 'simon') return false;
    final n = frame ~/ 2;
    return frame.isEven && n < s.leds.length && s.leds[n] == '$i';
  }

  @override
  Widget build(BuildContext context) {
    final box = widget.box;
    return ListenableBuilder(
      listenable: box,
      builder: (context, _) {
        final s = box.status;
        final index = stages.keys.toList().indexOf(s.state);
        final detail = switch (s.state) {
          'simon' =>
            'Round ${s.step} of 5. Watch the flashes, then press the same colors in order.',
          'binary' =>
            'Number ${s.step} of 3. Add the lit numbers, press green that many times, then yellow.',
          'combo' =>
            'Remember the 4 dial numbers, then press their colors: 8 red, 4 green, 2 blue, 1 yellow.',
          _ => 'No round is running.',
        };
        final press = box.pressSecondsLeft;
        // The back arrow asks before leaving a running round.
        return PopScope(
          canPop: !s.playing,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) confirmQuit();
          },
          child: ArcadeScaffold(
            title: 'LIVE GAME',
            actions: [
              IconButton(
                  tooltip: 'How to play',
                  icon: const Icon(Icons.help_outline),
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => HowToPlayScreen(box)))),
            ],
            children: [
              if (!box.online)
                const Panel(child: Text('Box offline. Showing the last update.')),
              Text(stages[s.state] ?? 'NO ROUND',
                  textAlign: TextAlign.center, style: pixel(18, purple)),
              const SizedBox(height: 12),
              Row(children: [
                for (var i = 0; i < 3; i++)
                  Expanded(
                    child: Container(
                        height: 10,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        color: i < index
                            ? green
                            : i == index
                                ? cyan
                                : panel),
                  ),
              ]),
              const SizedBox(height: 24),
              Text('ROUND TIME LEFT',
                  textAlign: TextAlign.center, style: pixel(10, cyan)),
              const SizedBox(height: 6),
              Text(clock(box.timeLeft),
                  textAlign: TextAlign.center,
                  style: pixel(40, box.timeLeft <= 30 ? red : cyan)),
              if (pressLimits[s.state] case final limit?)
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.timer_outlined,
                      color: press != null && press <= 2 ? red : yellow,
                      size: 20),
                  const SizedBox(width: 6),
                  Flexible(
                      child: press == null
                          ? Text(limit,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: yellow))
                          : Text('$press s left to press',
                              textAlign: TextAlign.center,
                              style: pixel(14, press <= 2 ? red : yellow))),
                ]),
              const SizedBox(height: 8),
              Center(child: Hearts(s.lives)),
              Panel(
                child: Column(children: [
                  Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [for (var i = 0; i < 4; i++) Lamp(i, on: lit(i))]),
                  const SizedBox(height: 12),
                  if (s.state == 'binary') ...[
                    const Text('Green presses'),
                    Text('${s.count}', style: pixel(36, green)),
                    const SizedBox(height: 8),
                  ],
                  Text(detail, textAlign: TextAlign.center),
                ]),
              ),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(s.lidClosed ? Icons.lock : Icons.lock_open,
                    color: s.lidClosed ? yellow : green),
                const SizedBox(width: 8),
                Text('${s.player} · lid ${s.lidClosed ? 'closed' : 'open'}'),
              ]),
              const SizedBox(height: 12),
              ArcadeButton('HINT SHOP',
                  color: yellow,
                  onPressed: s.playing
                      ? () => Navigator.push(context,
                          MaterialPageRoute(builder: (_) => HintScreen(box)))
                      : null),
              ArcadeButton('QUIT ROUND',
                  color: red, onPressed: s.playing ? confirmQuit : null),
            ],
          ),
        );
      },
    );
  }
}
