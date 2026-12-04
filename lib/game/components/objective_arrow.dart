import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../palette.dart';

/// Screen-space HUD element (added to the camera viewport): when the
/// current destination is off-screen, a neon chevron sits on the screen
/// edge pointing toward it, with the distance in metres.
class ObjectiveArrowComponent extends PositionComponent {
  ObjectiveArrowComponent({
    required this.target,
    required this.cameraCenter,
    required this.zoom,
    required this.distanceMeters,
  }) : super(priority: 100);

  /// Current destination in world space, or null for none.
  final Vector2? Function() target;
  final Vector2 Function() cameraCenter;
  final double Function() zoom;
  final int Function() distanceMeters;

  /// Insets keep the arrow clear of the Flutter HUD; set by the hosting
  /// screen through [LastDeliveryGame.setHudInsets].
  static const double _marginX = 34;
  double marginTop = 200;
  double marginBottom = 60;

  double _time = 0;
  Color color = GamePalette.cyan;

  static final TextPaint _text = TextPaint(
    style: const TextStyle(
      color: Color(0xFFE8F6FF),
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 1,
    ),
  );

  @override
  void update(double dt) => _time += dt;

  @override
  void render(Canvas canvas) {
    final Vector2? world = target();
    final Vector2 screen = findGame()!.size;
    if (world == null || screen.x <= 0) return;

    // World -> screen (camera has no rotation).
    final Vector2 rel = (world - cameraCenter())..scale(zoom());
    final Offset center = Offset(screen.x / 2, screen.y / 2);
    final Offset p = center + Offset(rel.x, rel.y);

    final Rect safe = Rect.fromLTRB(
      _marginX,
      marginTop,
      screen.x - _marginX,
      screen.y - marginBottom,
    );
    if (safe.contains(p)) return; // destination visible: beacon is enough

    // Intersect the ray centre->target with the safe rectangle.
    final Offset dir = p - center;
    final double sx = dir.dx == 0
        ? double.infinity
        : ((dir.dx > 0 ? safe.right : safe.left) - center.dx) / dir.dx;
    final double sy = dir.dy == 0
        ? double.infinity
        : ((dir.dy > 0 ? safe.bottom : safe.top) - center.dy) / dir.dy;
    final double s = math.min(sx.abs(), sy.abs());
    final Offset edge = center + dir * s;
    final double angle = math.atan2(dir.dy, dir.dx);
    final double pulse = 0.75 + 0.25 * math.sin(_time * 6);

    canvas.save();
    canvas.translate(edge.dx, edge.dy);
    canvas.drawCircle(
      Offset.zero,
      24,
      Paint()..color = const Color(0xCC050916),
    );
    canvas.drawCircle(
      Offset.zero,
      24,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = color.withValues(alpha: 0.8),
    );
    canvas.save();
    canvas.rotate(angle);
    canvas.drawPath(
      Path()
        ..moveTo(18 + 4 * pulse, 0)
        ..lineTo(8, -8)
        ..lineTo(11, 0)
        ..lineTo(8, 8)
        ..close(),
      Paint()..color = color,
    );
    canvas.restore();
    _text.render(
      canvas,
      '${distanceMeters()}m',
      Vector2(0, -2),
      anchor: Anchor.center,
    );
    canvas.restore();
  }
}
