import 'dart:math' as math;

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flutter/painting.dart';

import '../palette.dart';

enum CollectibleKind { coin, shard }

/// Coins (common) and the hidden data shard (one per mission).
class CollectibleComponent extends PositionComponent {
  CollectibleComponent({required this.kind, required Vector2 position})
    : super(
        position: position,
        size: Vector2.all(kind == CollectibleKind.coin ? 18 : 26),
        anchor: Anchor.center,
        priority: 7,
      );

  final CollectibleKind kind;
  bool collected = false;
  double _time = 0;
  late final CircleHitbox _hitbox;

  @override
  Future<void> onLoad() async {
    _time = position.x * 0.01; // de-sync animation between items
    _hitbox = CircleHitbox(
      radius: kind == CollectibleKind.coin ? 13 : 16,
      position: size / 2,
      anchor: Anchor.center,
      collisionType: CollisionType.passive,
      // Solid: a rider fully inside still counts as touching.
      isSolid: true,
    );
    add(_hitbox);
  }

  /// Marks as collected and plays a pop-and-vanish animation. Returns false
  /// if it was already collected.
  bool collect() {
    if (collected) return false;
    collected = true;
    _hitbox.removeFromParent();
    add(
      ScaleEffect.to(
        Vector2.all(1.8),
        EffectController(duration: 0.18),
        onComplete: removeFromParent,
      ),
    );
    return true;
  }

  @override
  void update(double dt) => _time += dt;

  @override
  void render(Canvas canvas) {
    final Offset c = Offset(size.x / 2, size.y / 2);
    final double fade = collected ? 0.5 : 1;
    if (kind == CollectibleKind.coin) {
      // Spinning coin: horizontal squash follows cos(t).
      final double squash = 0.25 + 0.75 * math.cos(_time * 4).abs();
      canvas.drawCircle(
        c,
        11,
        Paint()..color = GamePalette.amber.withValues(alpha: 0.18 * fade),
      );
      final Rect coin = Rect.fromCenter(
        center: c,
        width: 14 * squash,
        height: 14,
      );
      canvas.drawOval(
        coin,
        Paint()..color = GamePalette.amber.withValues(alpha: fade),
      );
      canvas.drawOval(
        coin.deflate(2.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0xFF7A5410).withValues(alpha: fade),
      );
    } else {
      // Data shard: floating, pulsing purple crystal.
      final double bob = math.sin(_time * 3) * 2;
      final double pulse = 0.5 + 0.5 * math.sin(_time * 5);
      final Offset p = c + Offset(0, bob);
      canvas.drawCircle(
        p,
        14 + pulse * 4,
        Paint()
          ..color = GamePalette.purple.withValues(alpha: 0.18 + 0.12 * pulse),
      );
      final Path gem = Path()
        ..moveTo(p.dx, p.dy - 11)
        ..lineTo(p.dx + 7, p.dy)
        ..lineTo(p.dx, p.dy + 11)
        ..lineTo(p.dx - 7, p.dy)
        ..close();
      canvas.drawPath(gem, Paint()..color = const Color(0xFF2A0F4A));
      canvas.drawPath(
        gem,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = GamePalette.purple,
      );
      canvas.drawLine(
        Offset(p.dx - 7, p.dy),
        Offset(p.dx + 7, p.dy),
        Paint()
          ..color = GamePalette.magenta
          ..strokeWidth = 1,
      );
    }
  }
}
