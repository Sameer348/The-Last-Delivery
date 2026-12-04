import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart';

import '../../models/mission.dart';
import '../palette.dart';

/// Glowing delivery beacon for the current stop. Pickups are amber,
/// drop-offs cyan. Riding into the ring completes the stop.
class DestinationComponent extends PositionComponent {
  DestinationComponent({
    required this.stopIndex,
    required this.stop,
    required Vector2 position,
  }) : super(
         position: position,
         size: Vector2.all(radius * 2),
         anchor: Anchor.center,
         priority: 5,
       );

  static const double radius = 34;

  final int stopIndex;
  final MissionStop stop;
  bool reached = false;
  double _time = 0;
  late final CircleHitbox _hitbox;

  static final TextPaint _labelPaint = TextPaint(
    style: const TextStyle(
      color: Color(0xFFE8F6FF),
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.5,
    ),
  );

  Color get color =>
      stop.kind == StopKind.pickup ? GamePalette.amber : GamePalette.cyan;

  @override
  Future<void> onLoad() async {
    _hitbox = CircleHitbox(
      radius: radius * 0.8,
      position: size / 2,
      anchor: Anchor.center,
      collisionType: CollisionType.passive,
      // Solid: a rider fully inside still counts as touching.
      isSolid: true,
    );
    add(_hitbox);
    // Pop in.
    scale = Vector2.zero();
    add(
      ScaleEffect.to(
        Vector2.all(1),
        EffectController(duration: 0.35, curve: Curves.easeOutBack),
      ),
    );
  }

  /// Plays the completion burst and removes the beacon.
  void markReached() {
    if (reached) return;
    reached = true;
    _hitbox.removeFromParent();
    add(
      ScaleEffect.to(
        Vector2.all(2.2),
        EffectController(duration: 0.3),
        onComplete: removeFromParent,
      ),
    );
  }

  @override
  void update(double dt) => _time += dt;

  @override
  void render(Canvas canvas) {
    final Offset c = Offset(size.x / 2, size.y / 2);
    final double alpha = reached ? 0.4 : 1;

    // Ground glow.
    canvas.drawCircle(
      c,
      radius * 1.6,
      Paint()
        ..shader = ui.Gradient.radial(c, radius * 1.6, <Color>[
          color.withValues(alpha: 0.35 * alpha),
          color.withValues(alpha: 0),
        ]),
    );
    // Expanding sonar rings.
    for (int i = 0; i < 2; i++) {
      final double t = ((_time * 0.9) + i * 0.5) % 1.0;
      canvas.drawCircle(
        c,
        radius * (0.4 + 0.8 * t),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color.withValues(alpha: (1 - t) * 0.8 * alpha),
      );
    }
    // Solid ring and rotating ticks.
    canvas.drawCircle(
      c,
      radius * 0.8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = color.withValues(alpha: alpha),
    );
    final Paint tick = Paint()
      ..color = color.withValues(alpha: alpha)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 4; i++) {
      final double a = _time * 1.5 + i * math.pi / 2;
      final Offset d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + d * radius * 0.95, c + d * radius * 1.15, tick);
    }
    // Package / pin icon.
    final Rect box = Rect.fromCenter(center: c, width: 14, height: 12);
    canvas.drawRect(box, Paint()..color = const Color(0xFF0E1430));
    canvas.drawRect(
      box,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color.withValues(alpha: alpha),
    );
    // Label above the beacon.
    _labelPaint.render(
      canvas,
      '${stop.kind == StopKind.pickup ? 'PICK UP' : 'DROP'} · ${stop.label.toUpperCase()}',
      Vector2(c.dx, c.dy - radius * 1.25),
      anchor: Anchor.bottomCenter,
    );
  }
}
