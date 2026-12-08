import 'package:flutter/material.dart';

import '../box_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Hints never reveal the combo itself.
const hints = {
  'simon': [
    'Say each color out loud as it flashes.',
    'Only one new color is added each round. Group the earlier ones.',
    'Rest a finger on each button so you can answer quickly.',
  ],
  'binary': [
    'Red is 8, green is 4, blue is 2, yellow is 1. Add the lit ones.',
    'Tap green once for every number in the total.',
    'Yellow submits. Count carefully before you press it.',
  ],
  'combo': [
    'Each number on the dial stands for one button.',
    '8 means red, 4 green, 2 blue, 1 yellow.',
    'Write down all four numbers before pressing anything.',
  ],
};

class HintScreen extends StatefulWidget {
  final BoxService box;
  const HintScreen(this.box, {super.key});

  @override
  State<HintScreen> createState() => _HintScreenState();
}

class _HintScreenState extends State<HintScreen> {
  bool waiting = false;

  Future<void> buy(String stage) async {
    setState(() => waiting = true);
    await widget.box.send('hint');
    // Recorded right away, in case the player leaves before the pause ends.
    final bought = widget.box.hintsBought;
    bought[stage] = (bought[stage] ?? 0) + 1;
    // One purchase at a time, so a double tap is not charged twice.
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    setState(() => waiting = false);
  }

  @override
  Widget build(BuildContext context) {
    final box = widget.box;
    return ListenableBuilder(
      listenable: box,
      builder: (context, _) {
        final stage = box.status.state;
        final list = hints[stage] ?? const <String>[];
        final count = box.hintsBought[stage] ?? 0;
        return ArcadeScaffold(
          title: 'HINT SHOP',
          children: [
            Text(clock(box.timeLeft),
                textAlign: TextAlign.center, style: pixel(28, cyan)),
            const SizedBox(height: 8),
            Text('Each hint costs ${box.settings.hintPenalty} seconds.',
                textAlign: TextAlign.center),
            for (final h in list.take(count)) Panel(child: Text(h)),
            const SizedBox(height: 12),
            ArcadeButton(
              waiting
                  ? 'BUYING...'
                  : list.isEmpty
                      ? 'NO ROUND'
                      : count >= list.length
                          ? 'NO MORE HINTS'
                          : 'BUY HINT',
              color: yellow,
              onPressed: !waiting && box.online && count < list.length
                  ? () => buy(stage)
                  : null,
            ),
          ],
        );
      },
    );
  }
}
