import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// Briefly scales its child up when [value] changes (HUD counters).
class PopOnChange extends StatefulWidget {
  const PopOnChange({
    super.key,
    required this.value,
    required this.child,
    this.scale = 1.22,
  });

  final Object value;
  final Widget child;
  final double scale;

  @override
  State<PopOnChange> createState() => _PopOnChangeState();
}

class _PopOnChangeState extends State<PopOnChange>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  @override
  void didUpdateWidget(PopOnChange oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (BuildContext context, Widget? child) {
        // Up fast, settle back with a small overshoot.
        final double t = _c.value;
        final double bump = t < 0.35
            ? Curves.easeOut.transform(t / 0.35)
            : 1 - Curves.easeOutBack.transform((t - 0.35) / 0.65);
        return Transform.scale(
          scale: 1 + (widget.scale - 1) * bump.clamp(-0.2, 1.0),
          child: child,
        );
      },
    );
  }
}

/// Fires full-screen edge flashes ([ScreenFlash] listens to it).
class FlashController extends ChangeNotifier {
  Color _color = const Color(0x00000000);
  double _strength = 0;
  Duration _duration = const Duration(milliseconds: 450);

  Color get color => _color;
  double get strength => _strength;
  Duration get duration => _duration;

  void flash(
    Color color, {
    double strength = 1,
    Duration duration = const Duration(milliseconds: 450),
  }) {
    _color = color;
    _strength = strength;
    _duration = duration;
    notifyListeners();
  }
}

/// Coloured vignette pulse around the screen edges (crash = red,
/// delivery = cyan...). Never intercepts touches.
class ScreenFlash extends StatefulWidget {
  const ScreenFlash({super.key, required this.controller});

  final FlashController controller;

  @override
  State<ScreenFlash> createState() => _ScreenFlashState();
}

class _ScreenFlashState extends State<ScreenFlash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_fire);
  }

  @override
  void didUpdateWidget(ScreenFlash oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_fire);
      widget.controller.addListener(_fire);
    }
  }

  void _fire() {
    _c
      ..duration = widget.controller.duration
      ..forward(from: 0);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_fire);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (BuildContext context, _) {
          final double t = _c.value;
          if (!_c.isAnimating || t >= 1) return const SizedBox.expand();
          final double a = (1 - t) * (1 - t) * widget.controller.strength;
          return CustomPaint(
            size: Size.infinite,
            painter: _EdgeGlowPainter(widget.controller.color, a),
          );
        },
      ),
    );
  }
}

class _EdgeGlowPainter extends CustomPainter {
  _EdgeGlowPainter(this.color, this.alpha);

  final Color color;
  final double alpha;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect r = Offset.zero & size;
    canvas.drawRect(
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          r.center,
          size.longestSide * 0.7,
          <Color>[
            color.withValues(alpha: 0),
            color.withValues(alpha: 0.12 * alpha),
            color.withValues(alpha: 0.55 * alpha),
          ],
          const <double>[0.35, 0.7, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(_EdgeGlowPainter old) =>
      old.alpha != alpha || old.color != color;
}
