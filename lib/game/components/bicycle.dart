import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../../models/bike.dart';
import '../palette.dart';

export '../../models/bike.dart';

/// Top-down bicycle sprite, drawn in code. Faces +x; the parent rotates it.
/// Wheels show spinning tread marks proportional to [speed].
class BicycleComponent extends PositionComponent {
  BicycleComponent({required this.stats})
    : super(size: Vector2(36, 12), anchor: Anchor.center);

  final BikeStats stats;

  /// Current speed (px/s), pushed by the player each frame.
  double speed = 0;

  double _wheelPhase = 0;

  static const double _wheelRadius = 7;

  @override
  void update(double dt) {
    // Wheel rotation = distance / radius.
    _wheelPhase = (_wheelPhase + speed * dt / _wheelRadius) % (2 * math.pi);
  }

  @override
  void render(Canvas canvas) {
    final double cy = size.y / 2;
    final Offset rear = Offset(_wheelRadius, cy);
    final Offset front = Offset(size.x - _wheelRadius, cy);

    // Headlight cone (drawn first so the bike sits on top of it).
    final double reach = 70 + speed * 0.15;
    final Path cone = Path()
      ..moveTo(front.dx + 2, cy - 2)
      ..lineTo(front.dx + reach, cy - 26)
      ..lineTo(front.dx + reach, cy + 26)
      ..lineTo(front.dx + 2, cy + 2)
      ..close();
    canvas.drawPath(
      cone,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(front.dx, cy),
          Offset(front.dx + reach, cy),
          <Color>[
            const Color(0xFFE8F6FF).withValues(alpha: 0.32),
            const Color(0xFFE8F6FF).withValues(alpha: 0),
          ],
        ),
    );

    // Wheels: dark tyres seen from above with moving tread ticks.
    for (final Offset w in <Offset>[rear, front]) {
      final Rect tyre = Rect.fromCenter(
        center: w,
        width: _wheelRadius * 2,
        height: 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(tyre, const Radius.circular(2)),
        Paint()..color = const Color(0xFF05060D),
      );
      final Paint tread = Paint()
        ..color = stats.frameColor.withValues(alpha: 0.6)
        ..strokeWidth = 1;
      for (int i = 0; i < 3; i++) {
        final double a = _wheelPhase + i * 2 * math.pi / 3;
        final double x = w.dx + math.cos(a) * _wheelRadius * 0.8;
        if (math.sin(a) > 0) {
          canvas.drawLine(Offset(x, w.dy - 2), Offset(x, w.dy + 2), tread);
        }
      }
    }

    // Frame + handlebar.
    final Paint frame = Paint()
      ..color = stats.frameColor
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(rear, front, frame);
    canvas.drawLine(
      Offset(front.dx - 3, cy - 7),
      Offset(front.dx - 3, cy + 7),
      frame..strokeWidth = 2,
    );

    // Tail light.
    canvas.drawCircle(
      Offset(1, cy),
      3,
      Paint()..color = GamePalette.red.withValues(alpha: 0.35),
    );
    canvas.drawCircle(Offset(1, cy), 1.5, Paint()..color = GamePalette.red);
  }
}
