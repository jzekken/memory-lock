import 'package:flutter/material.dart';

import '../box_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class GameMasterScreen extends StatefulWidget {
  final BoxService box;
  const GameMasterScreen(this.box, {super.key});

  @override
  State<GameMasterScreen> createState() => _GameMasterScreenState();
}

class _GameMasterScreenState extends State<GameMasterScreen> {
  late final combo =
      widget.box.settings.combo.split('').map(int.parse).toList();
  late double round =
      widget.box.settings.roundSeconds.clamp(60, 600).toDouble();
  late double penalty =
      widget.box.settings.hintPenalty.clamp(0, 60).toDouble();
  bool saving = false;

  /// True when the screen differs from the saved settings.
  bool get changed {
    final s = widget.box.settings;
    return combo.join() != s.combo ||
        round.round() != s.roundSeconds ||
        penalty.round() != s.hintPenalty;
  }

  @override
  void dispose() {
    widget.box.devSignOut(); // leaving the panel logs the dev out
    super.dispose();
  }

  void say(String text, {Color? color}) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
        backgroundColor: color,
        content: Text(text,
            style: color == null ? null : const TextStyle(color: navy))));

  Future<void> save() async {
    setState(() => saving = true);
    try {
      await widget.box.saveSettings(BoxSettings(
          combo: combo.join(),
          roundSeconds: round.round(),
          hintPenalty: penalty.round()));
      if (mounted) {
        say('Settings saved. They apply from the next round.', color: green);
      }
    } catch (_) {
      if (mounted) say('Could not save. Check the connection.', color: red);
    }
    if (mounted) setState(() => saving = false);
  }

  Future<void> command(String action, String done) async {
    await widget.box.send(action);
    if (mounted) say(done);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.box,
        builder: (context, _) => ArcadeScaffold(
          title: 'GAME MASTER',
          children: [
            Text('SECRET COMBO', style: pixel(11, cyan)),
            Panel(
              child: Column(children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (var i = 0; i < 4; i++)
                      Semantics(
                        button: true,
                        label: 'Position ${i + 1}: ${boxColorNames[combo[i]]}',
                        child: InkWell(
                          onTap: () =>
                              setState(() => combo[i] = (combo[i] + 1) % 4),
                          child: Lamp(combo[i], on: true),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                    'Tap a color to change it.\nStored as ${combo.join()}; '
                    'the dial shows ${combo.map((c) => boxWeights[c]).join(', ')}.',
                    textAlign: TextAlign.center),
              ]),
            ),
            Panel(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Round time: ${clock(round.round())}'),
                    Slider(
                        value: round,
                        min: 60,
                        max: 600,
                        divisions: 18,
                        onChanged: (v) => setState(() => round = v)),
                    Text('Hint penalty: ${penalty.round()} s'),
                    Slider(
                        value: penalty,
                        max: 60,
                        divisions: 12,
                        onChanged: (v) => setState(() => penalty = v)),
                  ]),
            ),
            ArcadeButton(saving ? 'SAVING...' : 'SAVE SETTINGS',
                onPressed: changed && !saving ? save : null),
            ArcadeButton('FORCE UNLOCK',
                color: red,
                onPressed: () => command('unlock', 'Unlock sent.')),
            ArcadeButton('RESET BOX',
                color: blue, onPressed: () => command('reset', 'Reset sent.')),
            const SizedBox(height: 8),
            Text(
                'Box: ${widget.box.online ? widget.box.status.state : 'offline'}'
                ' · lid ${widget.box.status.lidClosed ? 'closed' : 'open'}',
                textAlign: TextAlign.center),
          ],
        ),
      );
}
