import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/particles.dart';

/// One-shot particle effects built from Flame's particle system. Each
/// factory returns a self-removing [ParticleSystemComponent] positioned in
/// world space.
abstract final class Vfx {
  static final math.Random _rng = math.Random();

  /// Neon sparks flying out radially and slowing down (coins, crashes).
  static ParticleSystemComponent sparks({
    required Vector2 at,
    required Color color,
    int count = 12,
    double speed = 160,
    double lifespan = 0.45,
    double length = 7,
    double width = 2,
    int priority = 18,
  }) {
    return ParticleSystemComponent(
      position: at.clone(),
      priority: priority,
      particle: Particle.generate(
        count: count,
        lifespan: lifespan,
        generator: (int i) {
          final double a = _rng.nextDouble() * math.pi * 2;
          final Vector2 dir = Vector2(math.cos(a), math.sin(a));
          final double v = speed * (0.45 + _rng.nextDouble() * 0.55);
          final Paint paint = Paint()
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round;
          return AcceleratedParticle(
            speed: dir * v,
            acceleration: dir * (-v * 1.5),
            child: ComputedParticle(
              renderer: (Canvas c, Particle p) {
                final double t = p.progress;
                final double l = length * (1 - t) + 1;
                paint.color = Color.lerp(
                  const Color(0xFFFFFFFF),
                  color,
                  math.min(1, t * 2.5),
                )!.withValues(alpha: 1 - t);
                c.drawLine(Offset.zero, Offset(-dir.x * l, -dir.y * l), paint);
              },
            ),
          );
        },
      ),
    );
  }

  /// Expanding neon ring (delivery, shard, pickup).
  static ParticleSystemComponent ring({
    required Vector2 at,
    required Color color,
    double radius = 60,
    double lifespan = 0.6,
    double width = 3,
    int priority = 18,
  }) {
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final Paint glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * 4
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    return ParticleSystemComponent(
      position: at.clone(),
      priority: priority,
      particle: ComputedParticle(
        lifespan: lifespan,
        renderer: (Canvas c, Particle p) {
          final double t = p.progress;
          final double e = 1 - math.pow(1 - t, 3).toDouble();
          final double r = 6 + radius * e;
          glow.color = color.withValues(alpha: (1 - t) * 0.35);
          paint.color = color.withValues(alpha: 1 - t);
          c.drawCircle(Offset.zero, r, glow);
          c.drawCircle(Offset.zero, r, paint);
        },
      ),
    );
  }

  /// Tumbling chunks (crash debris).
  static ParticleSystemComponent debris({
    required Vector2 at,
    required Color color,
    int count = 7,
    double speed = 120,
    double lifespan = 0.7,
  }) {
    return ParticleSystemComponent(
      position: at.clone(),
      priority: 17,
      particle: Particle.generate(
        count: count,
        lifespan: lifespan,
        generator: (int i) {
          final double a = _rng.nextDouble() * math.pi * 2;
          final Vector2 dir = Vector2(math.cos(a), math.sin(a));
          final double v = speed * (0.4 + _rng.nextDouble() * 0.6);
          final double spin = (_rng.nextDouble() - 0.5) * 18;
          final double s = 2.5 + _rng.nextDouble() * 3;
          final Paint paint = Paint();
          return AcceleratedParticle(
            speed: dir * v,
            acceleration: dir * (-v * 1.3),
            child: ComputedParticle(
              renderer: (Canvas c, Particle p) {
                final double t = p.progress;
                paint.color = color.withValues(alpha: 1 - t * t);
                c.save();
                c.rotate(spin * t);
                c.drawRect(
                  Rect.fromCenter(center: Offset.zero, width: s, height: s),
                  paint,
                );
                c.restore();
              },
            ),
          );
        },
      ),
    );
  }

  /// A few droplets kicked up behind a wheel, moving along [velocity].
  static ParticleSystemComponent spray({
    required Vector2 at,
    required Vector2 velocity,
  }) {
    return ParticleSystemComponent(
      position: at.clone(),
      priority: 9,
      particle: Particle.generate(
        count: 3,
        lifespan: 0.32,
        generator: (int i) {
          final Vector2 v =
              velocity +
              Vector2(
                (_rng.nextDouble() - 0.5) * 70,
                (_rng.nextDouble() - 0.5) * 70,
              );
          final Paint paint = Paint();
          return AcceleratedParticle(
            speed: v,
            acceleration: v * -2.2,
            child: ComputedParticle(
              renderer: (Canvas c, Particle p) {
                paint.color = Color.fromRGBO(
                  180,
                  225,
                  255,
                  (1 - p.progress) * 0.55,
                );
                c.drawCircle(Offset.zero, 1.3, paint);
              },
            ),
          );
        },
      ),
    );
  }
}
