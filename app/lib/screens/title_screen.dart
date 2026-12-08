import 'dart:async';

import 'package:flutter/material.dart';

import '../box_service.dart';
import '../config.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'game_master_screen.dart';
import 'how_to_play_screen.dart';
import 'hud_screen.dart';
import 'leaderboard_screen.dart';

class TitleScreen extends StatefulWidget {
  final BoxService box;
  const TitleScreen(this.box, {super.key});

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> {
  String? selected;

  void open(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  Future<void> newPlayer() async {
    final p = await showDialog<Player>(
        context: context, builder: (_) => const _NewPlayerDialog());
    if (p == null) return;
    await widget.box.addPlayer(p);
    if (mounted) setState(() => selected = p.name);
  }

  Future<void> gameMaster() async {
    final ok = await showDialog<bool>(
        context: context, builder: (_) => _DevLoginDialog(widget.box));
    if (ok == true && mounted) open(GameMasterScreen(widget.box));
  }

  void start() => showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _GetReadyDialog(widget.box, selected!));

  @override
  Widget build(BuildContext context) {
    final box = widget.box;
    return ListenableBuilder(
      listenable: box,
      builder: (context, _) {
        final ready = box.online && selected != null;
        return ArcadeScaffold(
          actions: [
            IconButton(
                tooltip: 'Game Master',
                icon: const Icon(Icons.lock),
                onPressed: gameMaster),
          ],
          children: [
            Text('MEMORY\nLOCK',
                textAlign: TextAlign.center, style: pixel(30, purple)),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.circle, size: 12, color: box.online ? green : red),
              const SizedBox(width: 8),
              Text(box.online ? 'Box online' : 'Box offline'),
              if (AppConfig.demoMode) const Text('  ·  demo mode'),
            ]),
            const SizedBox(height: 20),
            Text('PLAYER', style: pixel(11, cyan)),
            Panel(
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (i, p) in box.players.indexed)
                  ChoiceChip(
                    avatar: Text(avatars[p.avatar] ?? '🦊'),
                    label: Text(p.name),
                    showCheckmark: false,
                    selected: selected == p.name,
                    selectedColor: boxColors[i % 4].withValues(alpha: .45),
                    onSelected: (_) => setState(() => selected = p.name),
                  ),
                ActionChip(
                    avatar: const Icon(Icons.add, size: 18),
                    label: const Text('New player'),
                    onPressed: newPlayer),
              ]),
            ),
            if (box.status.playing)
              ArcadeButton('WATCH ROUND',
                  color: cyan, onPressed: () => open(HudScreen(box)))
            else
              ArcadeButton('START',
                  onPressed: ready ? start : null),
            ArcadeButton('HOW TO PLAY',
                color: blue, onPressed: () => open(HowToPlayScreen(box))),
            ArcadeButton('LEADERBOARD',
                color: yellow, onPressed: () => open(LeaderboardScreen(box))),
            if (selected == null)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Pick a player to start.',
                    textAlign: TextAlign.center),
              ),
          ],
        );
      },
    );
  }
}

class _NewPlayerDialog extends StatefulWidget {
  const _NewPlayerDialog();

  @override
  State<_NewPlayerDialog> createState() => _NewPlayerDialogState();
}

class _NewPlayerDialogState extends State<_NewPlayerDialog> {
  final name = TextEditingController();
  String avatar = 'fox';

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('New player'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: name,
                autofocus: true,
                maxLength: 14,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Name')),
            Wrap(spacing: 4, children: [
              for (final e in avatars.entries)
                ChoiceChip(
                    label: Text(e.value, style: const TextStyle(fontSize: 22)),
                    showCheckmark: false,
                    selected: avatar == e.key,
                    onSelected: (_) => setState(() => avatar = e.key)),
            ]),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: name.text.trim().isEmpty
                  ? null
                  : () =>
                      Navigator.pop(context, Player(name.text.trim(), avatar)),
              child: const Text('Save')),
        ],
      );
}

class _DevLoginDialog extends StatefulWidget {
  final BoxService box;
  const _DevLoginDialog(this.box);

  @override
  State<_DevLoginDialog> createState() => _DevLoginDialogState();
}

class _DevLoginDialogState extends State<_DevLoginDialog> {
  final email = TextEditingController();
  final password = TextEditingController();
  String? error;
  bool busy = false;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> login() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    final result =
        await widget.box.devSignIn(email.text.trim(), password.text);
    if (!mounted) {
      if (result == null) await widget.box.devSignOut(); // dialog was closed
      return;
    }
    if (result == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        busy = false;
        error = result;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Dev account login'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: email,
                autofocus: true,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: const InputDecoration(labelText: 'Email')),
            TextField(
                controller: password,
                obscureText: true,
                onSubmitted: (_) => login(),
                decoration: InputDecoration(
                    labelText: 'Password',
                    errorText: error,
                    errorMaxLines: 3)),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: busy ? null : login,
              child: Text(busy ? 'Signing in...' : 'Log in')),
        ],
      );
}

/// Counts down so the player can get to the box, then starts the round.
/// The live screen replaces this dialog once the box reports the round.
class _GetReadyDialog extends StatefulWidget {
  final BoxService box;
  final String player;
  const _GetReadyDialog(this.box, this.player);

  @override
  State<_GetReadyDialog> createState() => _GetReadyDialogState();
}

class _GetReadyDialogState extends State<_GetReadyDialog> {
  int left = 3;
  bool failed = false;
  late final Timer timer;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  Future<void> tick() async {
    if (left > 1) {
      setState(() => left--);
      return;
    }
    timer.cancel();
    setState(() => left = 0);
    try {
      await widget.box.send('start', player: widget.player);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(left > 0 ? 'GET READY' : 'STARTING...',
            textAlign: TextAlign.center, style: pixel(14, cyan)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(
              '${widget.player}, stand at the box.\n'
              'Stage 1: watch the lights flash, then press the same colors.',
              textAlign: TextAlign.center),
          const SizedBox(height: 20),
          if (failed)
            const Text('Could not reach the box. Check the connection.',
                textAlign: TextAlign.center, style: TextStyle(color: red))
          else if (left > 0)
            Text('$left', style: pixel(48, purple))
          else ...[
            const CircularProgressIndicator(),
            const SizedBox(height: 12),
            const Text('Waiting for the box...'),
          ],
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(left > 0 ? 'Cancel' : 'Close')),
        ],
      );
}
