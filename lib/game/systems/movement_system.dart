import 'dart:math' as math;

import 'package:flame/extensions.dart';

import '../components/bicycle.dart';
import '../map/city_layout.dart';

/// Mutable kinematic state of the rider.
class RiderState {
  RiderState({required this.position, this.heading = 0, this.speed = 0});

  final Vector2 position;

  /// Facing direction in radians (0 = east, pi/2 = south; screen space).
  double heading;

  /// Forward speed in world pixels per second (never negative).
  double speed;

  Vector2 get direction => Vector2(math.cos(heading), math.sin(heading));
}

/// Result of one movement step, for effects and (later) collision penalties.
class MovementResult {
  const MovementResult({required this.hitWall, required this.impact});

  final bool hitWall;

  /// Speed lost to the wall this step (px/s). 0 when nothing was hit.
  final double impact;
}

/// Pure bicycle physics + tile collision. Has no Flame component
/// dependencies so it can be unit tested in isolation.
///
/// Model:
///  * The joystick gives a desired direction and throttle (its length).
///  * The bike turns toward that direction at a limited rate, which falls
///    as speed rises (bikes can't pivot at full speed).
///  * Target speed = throttle x max speed x surface factor, reduced when
///    the desired direction is far from the current heading, so sharp turns
///    naturally slow the bike instead of drifting.
///  * Speed approaches target using acceleration / braking / coasting drag.
///  * Displacement is resolved against solid tiles one axis at a time, which
///    lets the rider slide along walls instead of sticking.
class MovementSystem {
  const MovementSystem({required this.layout, this.halfExtent = 9});

  final CityLayout layout;

  /// Half-size of the rider's collision box in world pixels.
  final double halfExtent;

  static const double deadZone = 0.12;

  MovementResult step(
    RiderState s,
    Vector2 input,
    BikeStats stats,
    double dt, {
    double surfaceMultiplier = 1,
  }) {
    if (dt <= 0) return const MovementResult(hitWall: false, impact: 0);

    final double magnitude = math.min(1, input.length);
    double targetSpeed = 0;
    bool throttling = false;

    if (magnitude > deadZone) {
      throttling = true;
      final double desired = math.atan2(input.y, input.x);
      final double diff = wrapAngle(desired - s.heading);

      // Turning: slower at speed, quicker when nearly stopped.
      final double speedRatio = (s.speed / stats.maxSpeed).clamp(0.0, 1.0);
      double rate = stats.turnRate * (1 - 0.4 * speedRatio);
      if (s.speed < 40) rate *= 1.6;
      final double maxTurn = rate * dt;
      s.heading = wrapAngle(s.heading + diff.clamp(-maxTurn, maxTurn));

      final double throttle = (magnitude - deadZone) / (1 - deadZone);
      final double alignment = math.max(0, math.cos(diff));
      final double surface =
          layout.surfaceFactorAt(s.position.x, s.position.y) *
          surfaceMultiplier;
      targetSpeed =
          stats.maxSpeed * throttle * surface * (0.3 + 0.7 * alignment);
    }

    if (s.speed < targetSpeed) {
      s.speed = math.min(targetSpeed, s.speed + stats.acceleration * dt);
    } else {
      final double decel = throttling ? stats.braking : stats.coastDrag;
      s.speed = math.max(targetSpeed, s.speed - decel * dt);
    }

    final double before = s.speed;
    final Vector2 delta = s.direction..scale(s.speed * dt);
    final bool hit = resolve(s.position, delta);
    if (hit) {
      // Effective speed becomes whatever motion survived the collision
      // (the component parallel to the wall).
      final double moved = delta.length;
      s.speed = moved / dt;
      // Glancing hit: align the bike with the wall so it scrapes along it.
      // Without this, speed would be re-projected every frame and decay
      // geometrically, making walls feel sticky.
      if (moved > 1e-3) s.heading = math.atan2(delta.y, delta.x);
    }
    return MovementResult(
      hitWall: hit,
      impact: hit ? math.max(0, before - s.speed) : 0,
    );
  }

  /// Moves [position] by [delta] (mutated to the actually applied
  /// displacement), stopping at solid tiles. Returns true if blocked.
  bool resolve(Vector2 position, Vector2 delta) {
    const double eps = 0.01;
    const double t = CityLayout.tileSize;
    final double he = halfExtent;
    bool hit = false;
    final double startX = position.x;
    final double startY = position.y;

    // X axis.
    double nx = position.x + delta.x;
    if (delta.x != 0 && _overlapsSolid(nx, position.y)) {
      hit = true;
      nx = delta.x > 0
          ? ((nx + he) / t).floor() * t - he - eps
          : (((nx - he) / t).floor() + 1) * t + he + eps;
    }
    position.x = nx;

    // Y axis.
    double ny = position.y + delta.y;
    if (delta.y != 0 && _overlapsSolid(position.x, ny)) {
      hit = true;
      ny = delta.y > 0
          ? ((ny + he) / t).floor() * t - he - eps
          : (((ny - he) / t).floor() + 1) * t + he + eps;
    }
    position.y = ny;

    delta.setValues(position.x - startX, position.y - startY);
    return hit;
  }

  bool _overlapsSolid(double cx, double cy) {
    const double t = CityLayout.tileSize;
    final int x0 = ((cx - halfExtent) / t).floor();
    final int x1 = ((cx + halfExtent) / t).floor();
    final int y0 = ((cy - halfExtent) / t).floor();
    final int y1 = ((cy + halfExtent) / t).floor();
    for (int y = y0; y <= y1; y++) {
      for (int x = x0; x <= x1; x++) {
        if (layout.isSolid(x, y)) return true;
      }
    }
    return false;
  }

  /// Wraps an angle into (-pi, pi].
  static double wrapAngle(double a) {
    double r = (a + math.pi) % (2 * math.pi);
    if (r < 0) r += 2 * math.pi;
    return r - math.pi;
  }
}
