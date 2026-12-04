import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../palette.dart';
import '../systems/level_builder.dart';

/// Static street obstacle. Barriers and crates are solid (the rider is
/// pushed out of them); oil slicks are ridden over but cut grip.
class ObstacleComponent extends PositionComponent {
  ObstacleComponent(this.spec)
    : super(
        position: spec.position.clone(),
        size: Vector2.all(spec.kind == ObstacleKind.oilSlick ? 40 : 26),
        anchor: Anchor.center,
        priority: 6,
      );

  final ObstacleSpec spec;

  double get radius => spec.kind == ObstacleKind.oilSlick ? 18 : 12;
  bool get solid => spec.solid;

  double _time = 0;

  @override
  Future<void> onLoad() async {
    add(
      CircleHitbox(
        radius: radius,
        position: size / 2,
        anchor: Anchor.center,
        collisionType: CollisionType.passive,
        // Solid: a rider fully inside still counts as touching.
        isSolid: true,
      ),
    );
  }

  @override
  void update(double dt) => _time += dt;

  @override
  void render(Canvas canvas) {
    final Offset c = Offset(size.x / 2, size.y / 2);
    switch (spec.kind) {
      case ObstacleKind.barrier:
        canvas.drawRect(
          Rect.fromCenter(
            center: c + const Offset(3, 4),
            width: 26,
            height: 12,
          ),
          Paint()..color = const Color(0x88000000),
        );
        final Rect r = Rect.fromCenter(center: c, width: 26, height: 12);
        canvas.drawRect(r, Paint()..color = const Color(0xFF1A1A1A));
        final Paint stripe = Paint()..color = GamePalette.amber;
        canvas.save();
        canvas.clipRect(r);
        for (double x = r.left - 12; x < r.right; x += 8) {
          canvas.drawPath(
            Path()
              ..moveTo(x, r.bottom)
              ..lineTo(x + 4, r.bottom)
              ..lineTo(x + 12, r.top)
              ..lineTo(x + 8, r.top)
              ..close(),
            stripe,
          );
        }
        canvas.restore();
        // Blinking warning lamp.
        final bool on = (_time * 2).floor().isEven;
        canvas.drawCircle(
          c + const Offset(0, -8),
          on ? 5 : 3,
          Paint()..color = GamePalette.amber.withValues(alpha: on ? 0.35 : 0.1),
        );
        canvas.drawCircle(
          c + const Offset(0, -8),
          2,
          Paint()..color = on ? GamePalette.amber : const Color(0xFF6B5420),
        );
      case ObstacleKind.crates:
        for (final (Offset o, double s) in <(Offset, double)>[
          (const Offset(-5, -3), 14),
          (const Offset(5, 4), 12),
        ]) {
          final Rect box = Rect.fromCenter(center: c + o, width: s, height: s);
          canvas.drawRect(
            box.shift(const Offset(2, 3)),
            Paint()..color = const Color(0x88000000),
          );
          canvas.drawRect(box, Paint()..color = const Color(0xFF4A3524));
          canvas.drawRect(
            box,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2
              ..color = const Color(0xFF8C6A45),
          );
          canvas.drawLine(
            box.topLeft,
            box.bottomRight,
            Paint()
              ..color = const Color(0xFF8C6A45)
              ..strokeWidth = 1,
          );
        }
      case ObstacleKind.oilSlick:
        final Rect oval = Rect.fromCenter(center: c, width: 38, height: 24);
        canvas.drawOval(oval, Paint()..color = const Color(0xCC05060D));
        // Iridescent sheen slowly shifting hue.
        final double phase = _time * 0.8;
        canvas.drawOval(
          oval.deflate(4),
          Paint()
            ..shader = ui.Gradient.sweep(
              c,
              <Color>[
                GamePalette.purple.withValues(alpha: 0.35),
                GamePalette.cyan.withValues(alpha: 0.25),
                GamePalette.magenta.withValues(alpha: 0.3),
                GamePalette.purple.withValues(alpha: 0.35),
              ],
              // dart:ui requires explicit stops for more than two colours.
              const <double>[0, 0.33, 0.66, 1],
              TileMode.clamp,
              phase % (2 * math.pi),
              phase % (2 * math.pi) + 2 * math.pi,
            ),
        );
    }
  }
}
