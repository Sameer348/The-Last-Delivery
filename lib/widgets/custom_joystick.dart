import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../game/input/player_input.dart';
import '../services/haptics.dart';

/// Floating virtual joystick.
///
/// * Touch anywhere inside this widget's area: the base appears under the
///   thumb (so the player never has to find a fixed control).
/// * Drag to steer; distance from the base sets throttle.
/// * Dragging past the rim pulls the base along behind the thumb, so the
///   stick never "runs out" during long turns.
/// * Uses raw pointer events ([Listener]) rather than gesture recognisers
///   to avoid drag-slop latency, and tracks exactly one pointer so a second
///   finger can't hijack steering.
///
/// When idle a faint ghost stick is shown at [restAlignment] as a hint.
class CustomJoystick extends StatefulWidget {
  const CustomJoystick({
    super.key,
    required this.input,
    this.radius = 58,
    this.restAlignment = const Alignment(-0.55, 0.62),
    this.enabled = true,
  });

  final PlayerInput input;
  final double radius;
  final Alignment restAlignment;
  final bool enabled;

  @override
  State<CustomJoystick> createState() => _CustomJoystickState();
}

class _CustomJoystickState extends State<CustomJoystick> {
  int? _pointer;
  Offset? _base;
  Offset _knob = Offset.zero; // relative to base
  Size _area = Size.zero;
  bool _everUsed = false;

  double get _r => widget.radius;

  @override
  void didUpdateWidget(CustomJoystick oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && _pointer != null) _release();
  }

  Offset _clampBase(Offset p) {
    final double m = _r + 12;
    return Offset(
      p.dx.clamp(m, math.max(m, _area.width - m)),
      p.dy.clamp(m, math.max(m, _area.height - m)),
    );
  }

  void _onDown(PointerDownEvent e) {
    if (!widget.enabled || _pointer != null) return;
    Haptics.selection();
    setState(() {
      _pointer = e.pointer;
      _base = _clampBase(e.localPosition);
      _knob = e.localPosition - _base!;
      _everUsed = true;
    });
    _push();
  }

  void _onMove(PointerMoveEvent e) {
    if (e.pointer != _pointer || _base == null) return;
    Offset delta = e.localPosition - _base!;
    final double dist = delta.distance;
    if (dist > _r) {
      // Drag the base so the thumb stays at the rim.
      final Offset dir = delta / dist;
      _base = _base! + dir * (dist - _r);
      delta = dir * _r;
    }
    setState(() => _knob = delta);
    _push();
  }

  void _onUp(PointerEvent e) {
    if (e.pointer == _pointer) _release();
  }

  void _release() {
    widget.input.setJoystick(0, 0);
    setState(() {
      _pointer = null;
      _base = null;
      _knob = Offset.zero;
    });
  }

  void _push() => widget.input.setJoystick(_knob.dx / _r, _knob.dy / _r);

  @override
  void dispose() {
    widget.input.setJoystick(0, 0);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        _area = constraints.biggest;
        final Offset rest = widget.restAlignment.alongSize(_area);
        final bool active = _base != null;
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onDown,
          onPointerMove: _onMove,
          onPointerUp: _onUp,
          onPointerCancel: _onUp,
          child: Semantics(
            label: 'Steering joystick. Touch and drag to ride.',
            child: RepaintBoundary(
              child: CustomPaint(
                size: _area,
                painter: _JoystickPainter(
                  base: _base ?? _clampBase(rest),
                  knob: _knob,
                  radius: _r,
                  active: active,
                  showHint: !_everUsed && widget.enabled,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _JoystickPainter extends CustomPainter {
  _JoystickPainter({
    required this.base,
    required this.knob,
    required this.radius,
    required this.active,
    required this.showHint,
  });

  final Offset base;
  final Offset knob;
  final double radius;
  final bool active;
  final bool showHint;

  @override
  void paint(Canvas canvas, Size size) {
    final double a = active ? 1 : 0.35;
    final double deflection = (knob.distance / radius).clamp(0.0, 1.0);

    // Base disc.
    canvas.drawCircle(
      base,
      radius,
      Paint()..color = AppColors.navy.withValues(alpha: 0.45 * a),
    );
    // Outer ring with bloom that brightens as throttle increases.
    if (active) {
      canvas.drawCircle(
        base,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..color = AppColors.cyan.withValues(alpha: 0.12 + 0.25 * deflection)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }
    canvas.drawCircle(
      base,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = AppColors.cyan.withValues(alpha: 0.7 * a),
    );
    // Direction ticks.
    final Paint tick = Paint()
      ..color = AppColors.cyan.withValues(alpha: 0.4 * a)
      ..strokeWidth = 2;
    for (int i = 0; i < 4; i++) {
      final double ang = i * math.pi / 2;
      final Offset d = Offset(math.cos(ang), math.sin(ang));
      canvas.drawLine(base + d * (radius - 10), base + d * (radius - 4), tick);
    }

    // Throttle arc pointing toward the knob.
    if (active && deflection > 0.05) {
      final double ang = math.atan2(knob.dy, knob.dx);
      canvas.drawArc(
        Rect.fromCircle(center: base, radius: radius + 6),
        ang - 0.5 * deflection,
        deflection,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = AppColors.purple,
      );
    }

    // Knob.
    final Offset k = base + knob;
    final double kr = radius * 0.42;
    canvas.drawCircle(
      k,
      kr,
      Paint()
        ..color = AppColors.cyan.withValues(alpha: 0.25 * a)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(
      k,
      kr,
      Paint()..color = const Color(0xFF0E1A3E).withValues(alpha: 0.9 * a + 0.1),
    );
    canvas.drawCircle(
      k,
      kr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.cyan.withValues(alpha: a),
    );

    if (showHint) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: 'DRAG TO RIDE',
          style: AppText.label.copyWith(color: AppColors.cyan),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, base + Offset(-tp.width / 2, radius + 14));
      tp.dispose();
    }
  }

  @override
  bool shouldRepaint(_JoystickPainter old) =>
      old.base != base ||
      old.knob != knob ||
      old.active != active ||
      old.showHint != showHint ||
      old.radius != radius;
}
