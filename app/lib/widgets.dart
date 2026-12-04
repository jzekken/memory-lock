import 'dart:math';

import 'package:flutter/material.dart';

import 'theme.dart';

/// Screen frame with the faint pixel grid behind it.
class ArcadeScaffold extends StatelessWidget {
  final String? title;
  final List<Widget> children;
  final List<Widget>? actions;
  final Widget? overlay;
  const ArcadeScaffold(
      {super.key,
      this.title,
      required this.children,
      this.actions,
      this.overlay});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: title == null ? null : Text(title!, style: pixel(12, cyan)),
            actions: actions),
        body: CustomPaint(
          painter: _Grid(),
          child: Stack(children: [
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: ListView(
                      padding: const EdgeInsets.all(20), children: children),
                ),
              ),
            ),
            if (overlay != null)
              Positioned.fill(child: IgnorePointer(child: overlay)),
          ]),
        ),
      );
}

class _Grid extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Colors.white.withValues(alpha: .04);
    for (double x = 0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (double y = 0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_Grid old) => false;
}

/// Chunky button with a 4 px dark bottom edge that presses down.
class ArcadeButton extends StatefulWidget {
  final String label;
  final Color color;
  final VoidCallback? onPressed;
  const ArcadeButton(this.label,
      {super.key, this.color = green, this.onPressed});

  @override
  State<ArcadeButton> createState() => _ArcadeButtonState();
}

class _ArcadeButtonState extends State<ArcadeButton> {
  bool down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final color = enabled ? widget.color : Colors.grey.shade700;
    return Semantics(
      button: true,
      enabled: enabled,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => down = true) : null,
        onTapCancel: () => setState(() => down = false),
        onTapUp: enabled ? (_) => setState(() => down = false) : null,
        onTap: widget.onPressed,
        child: Container(
          margin: EdgeInsets.only(top: down ? 10 : 6, bottom: 6),
          padding: EdgeInsets.only(bottom: down ? 0 : 4),
          decoration: BoxDecoration(
              color: Color.lerp(color, Colors.black, .55),
              borderRadius: BorderRadius.circular(8)),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
            decoration: BoxDecoration(
                color: color, borderRadius: BorderRadius.circular(8)),
            child: Text(widget.label,
                textAlign: TextAlign.center,
                style: pixel(11, navy).copyWith(shadows: const [])),
          ),
        ),
      ),
    );
  }
}

class Panel extends StatelessWidget {
  final Widget child;
  const Panel({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: panel,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: purple.withValues(alpha: .5))),
        child: child,
      );
}

/// A lamp that mirrors one of the box's LEDs.
class Lamp extends StatelessWidget {
  final int index;
  final bool on;
  const Lamp(this.index, {super.key, required this.on});

  @override
  Widget build(BuildContext context) {
    final c = boxColors[index];
    return Column(mainAxisSize: MainAxisSize.min, children: [
      AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? c : c.withValues(alpha: .18),
          boxShadow: on ? [BoxShadow(color: c, blurRadius: 18)] : null,
        ),
      ),
      const SizedBox(height: 6),
      Text('${boxWeights[index]}'),
    ]);
  }
}

/// Life hearts. They shake when one is lost.
class Hearts extends StatefulWidget {
  final int lives;
  const Hearts(this.lives, {super.key});

  @override
  State<Hearts> createState() => _HeartsState();
}

class _HeartsState extends State<Hearts> with SingleTickerProviderStateMixin {
  late final AnimationController shake = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 600));

  @override
  void didUpdateWidget(Hearts old) {
    super.didUpdateWidget(old);
    if (widget.lives < old.lives) shake.forward(from: 0);
  }

  @override
  void dispose() {
    shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: shake,
        builder: (_, child) => Transform.translate(
            offset: Offset(sin(shake.value * pi * 8) * 8 * (1 - shake.value), 0),
            child: child),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < 2; i++)
            Icon(i < widget.lives ? Icons.favorite : Icons.favorite_border,
                color: red, size: 34, semanticLabel: 'life'),
        ]),
      );
}

class Confetti extends StatefulWidget {
  const Confetti({super.key});

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController c =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))
        ..forward();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: c,
      builder: (context, child) => CustomPaint(painter: _Bits(c.value)));
}

class _Bits extends CustomPainter {
  final double t;
  _Bits(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    final r = Random(7);
    for (var i = 0; i < 90; i++) {
      final x = r.nextDouble() * size.width + sin(t * 10 + i) * 12;
      final y = -r.nextDouble() * size.height + t * size.height * 2;
      canvas.drawRect(
          Rect.fromLTWH(x, y, 7, 7), Paint()..color = boxColors[i % 4]);
    }
  }

  @override
  bool shouldRepaint(_Bits old) => old.t != t;
}
