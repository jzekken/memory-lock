import 'package:flutter/material.dart';

import '../box_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// The rules, matching what the box's firmware actually does.
class HowToPlayScreen extends StatelessWidget {
  final BoxService box;
  const HowToPlayScreen(this.box, {super.key});

  Widget section(String title, List<String> lines, {Widget? extra}) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: pixel(11, cyan)),
          const SizedBox(height: 8),
          for (final line in lines)
            Padding(
                padding: const EdgeInsets.only(bottom: 6), child: Text(line)),
          ?extra,
        ]),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: box,
        builder: (context, _) => ArcadeScaffold(
          title: 'HOW TO PLAY',
          children: [
            section('GOAL', [
              'Clear 3 puzzle stages before the time runs out, and the box '
                  'unlocks.',
            ]),
            section('GET STARTED', [
              '1. Wait for "Box online" on the title screen.',
              '2. Pick a player, or tap "New player".',
              '3. Tap START. The box beeps twice.',
              '4. Press the buttons on the box. This app shows your progress; '
                  'it does not press the buttons.',
              'Using the Wokwi simulator? Click the diagram, then use keys '
                  '1, 2, 3 and 4.',
            ]),
            section(
              'THE FOUR BUTTONS',
              ['Each color also has a number:'],
              extra: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (var i = 0; i < 4; i++)
                      Column(children: [
                        Lamp(i, on: true),
                        Text('${boxColorNames[i]}\nkey ${i + 1}',
                            textAlign: TextAlign.center),
                      ]),
                  ]),
            ),
            section('STAGE 1: SIMON SAYS', [
              'The lights flash a color pattern. Wait until it finishes, then '
                  'press the same colors in the same order.',
              'The pattern grows by one each round. Clear 5 rounds.',
              'You have 5 seconds for each press.',
            ]),
            section('STAGE 2: BINARY CODE', [
              'Some lights stay on. Add up their numbers.',
              'Press GREEN that many times, then press YELLOW to submit.',
              'Example: green (4) and yellow (1) are lit. 4 + 1 = 5, so press '
                  'green 5 times, then yellow.',
              'Get 3 answers right. You have 15 seconds between presses.',
            ]),
            section('STAGE 3: SECRET COMBO', [
              'The dial on the box points at 4 numbers, one after another. '
                  'Remember them.',
              'Turn each number into its color (8 red, 4 green, 2 blue, '
                  '1 yellow) and press the 4 colors in order.',
              'Example: 2, 8, 1, 4 means blue, red, yellow, green.',
              'You have 10 seconds for each press.',
            ]),
            section('LIVES, TIME AND HINTS', [
              'You have 2 lives. A wrong or late press costs one, and the '
                  'stage starts over.',
              'You have ${clock(box.settings.roundSeconds)} for the whole '
                  'game. Outside Stage 3, the dial shows the time left.',
              'Stuck? Open the Hint Shop during a game. Each hint costs '
                  '${box.settings.hintPenalty} seconds.',
              'The game ends if you lose both lives or run out of time.',
            ]),
            ArcadeButton('GOT IT', onPressed: () => Navigator.pop(context)),
          ],
        ),
      );
}
