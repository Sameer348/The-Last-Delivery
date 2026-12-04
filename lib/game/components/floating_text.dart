import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

/// Short-lived "+25" style score popup that rises and fades.
class FloatingTextComponent extends PositionComponent {
  FloatingTextComponent({
    required this.text,
    required Vector2 position,
    required this.color,
    this.lifetime = 0.9,
  }) : super(position: position, anchor: Anchor.center, priority: 20);

  final String text;
  final Color color;
  final double lifetime;
  double _age = 0;

  @override
  void update(double dt) {
    _age += dt;
    position.y -= 38 * dt;
    if (_age >= lifetime) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final double a = (1 - _age / lifetime).clamp(0.0, 1.0);
    TextPaint(
      style: TextStyle(
        color: color.withValues(alpha: a),
        fontSize: 15,
        fontWeight: FontWeight.w800,
        letterSpacing: 1,
        shadows: <Shadow>[
          Shadow(color: color.withValues(alpha: 0.6 * a), blurRadius: 8),
        ],
      ),
    ).render(canvas, text, Vector2.zero(), anchor: Anchor.center);
  }
}
