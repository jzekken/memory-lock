import 'package:flutter/material.dart';

import 'box_service.dart';
import 'config.dart';
import 'models.dart';
import 'screens/hud_screen.dart';
import 'screens/result_screen.dart';
import 'screens/title_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final box = AppConfig.demoMode
        ? DemoBoxService()
        : await FirebaseBoxService.connect();
    runApp(MemoryLockApp(box));
  } catch (e) {
    runApp(MaterialApp(
      theme: ThemeData.dark(),
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not connect to Firebase.\n'
                'Check lib/config.dart and your internet, then restart.\n\n$e'),
          ),
        ),
      ),
    ));
  }
}

class MemoryLockApp extends StatefulWidget {
  final BoxService box;
  const MemoryLockApp(this.box, {super.key});

  @override
  State<MemoryLockApp> createState() => _MemoryLockAppState();
}

class _MemoryLockAppState extends State<MemoryLockApp> {
  final nav = GlobalKey<NavigatorState>();
  String? last; // null until the first live status arrives

  @override
  void initState() {
    super.initState();
    widget.box.addListener(_follow);
  }

  @override
  void dispose() {
    widget.box.removeListener(_follow);
    super.dispose();
  }

  /// Opens the live screen when a round starts and the result when it ends.
  void _follow() {
    final box = widget.box;
    if (!box.online) return; // ignore leftovers from a box that is off
    final s = box.status;
    if (s.state == last) return;
    final before = last;
    last = s.state;
    if (s.playing && !BoxStatus.isPlaying(before ?? 'idle')) {
      _show(HudScreen(box));
    } else if (s.finished && before != null) {
      _show(ResultScreen(box));
    }
  }

  void _show(Widget screen) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      nav.currentState?.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => screen), (r) => r.isFirst);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Memory Lock',
        debugShowCheckedModeBanner: false,
        theme: arcadeTheme(),
        navigatorKey: nav,
        home: TitleScreen(widget.box),
      );
}
