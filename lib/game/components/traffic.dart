import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../palette.dart';
import '../systems/lane_planner.dart';
import '../systems/level_builder.dart';
import '../systems/movement_system.dart';

/// A single car following lanes. Movement decisions are made by the
/// [TrafficComponent]; the car itself only stores its state and renders.
class CarComponent extends PositionComponent {
  CarComponent({
    required Vector2 position,
    required this.heading,
    required this.cruiseSpeed,
    required this.body,
    required this.glow,
  }) : super(
         position: position,
         size: Vector2(42, 21),
         anchor: Anchor.center,
         angle: heading.angle,
         priority: 8,
       );

  Heading4 heading;
  LanePlan? plan;
  final double cruiseSpeed;
  final Color body;
  final Color glow;

  double speed = 0;

  /// Seconds spent (nearly) stopped; used to break gridlock.
  double stuckTime = 0;

  /// While > 0 the car ignores other cars (not the rider).
  double ghostTime = 0;

  Vector2 get velocity => Vector2(heading.dx * speed, heading.dy * speed);

  @override
  Future<void> onLoad() async {
    add(
      RectangleHitbox(
        size: Vector2(38, 18),
        position: size / 2,
        anchor: Anchor.center,
        collisionType: CollisionType.passive,
        // Solid: a rider fully inside still counts as touching.
        isSolid: true,
      ),
    );
  }

  /// Smoothly rotates the visual toward the travel direction.
  void updateVisual(double dt) {
    final double diff = MovementSystem.wrapAngle(heading.angle - angle);
    final double step = 9 * dt;
    angle += diff.clamp(-step, step);
  }

  @override
  void render(Canvas canvas) {
    final double w = size.x, h = size.y;
    final Rect bodyRect = Rect.fromLTWH(0, 0, w, h);

    // Shadow and neon underglow.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        bodyRect.shift(const Offset(3, 4)),
        const Radius.circular(6),
      ),
      Paint()..color = const Color(0x88000000),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bodyRect.inflate(4), const Radius.circular(9)),
      Paint()..color = glow.withValues(alpha: 0.18),
    );

    // Body with a roof highlight.
    canvas.drawRRect(
      RRect.fromRectAndRadius(bodyRect, const Radius.circular(6)),
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, 0), Offset(0, h), <Color>[
          Color.lerp(body, const Color(0xFFFFFFFF), 0.18)!,
          body,
        ]),
    );
    // Windshield (front) and rear window.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.62, 3, w * 0.16, h - 6),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFF0B1230),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.14, 4, w * 0.12, h - 8),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFF0B1230),
    );
    // Headlight cones and lamps.
    final Paint beam = Paint()
      ..shader = ui.Gradient.linear(
        Offset(w, h / 2),
        Offset(w + 46, h / 2),
        <Color>[
          const Color(0xFFFFF3C4).withValues(alpha: 0.28),
          const Color(0xFFFFF3C4).withValues(alpha: 0),
        ],
      );
    canvas.drawPath(
      Path()
        ..moveTo(w, 2)
        ..lineTo(w + 46, -8)
        ..lineTo(w + 46, h + 8)
        ..lineTo(w, h - 2)
        ..close(),
      beam,
    );
    final Paint lamp = Paint()..color = const Color(0xFFFFF3C4);
    canvas.drawCircle(Offset(w - 1.5, 4), 1.8, lamp);
    canvas.drawCircle(Offset(w - 1.5, h - 4), 1.8, lamp);
    // Brake lights brighten when slowing.
    final Paint tail = Paint()
      ..color = GamePalette.red.withValues(
        alpha: speed < cruiseSpeed * 0.6 ? 1 : 0.55,
      );
    canvas.drawRect(Rect.fromLTWH(0, 2, 2.5, 4), tail);
    canvas.drawRect(Rect.fromLTWH(0, h - 6, 2.5, 4), tail);
  }
}

/// Owns and drives all cars.
///
/// Each frame, for every car:
///  1. Look ahead in a narrow box along its lane for other cars and the
///     rider, and slow down / stop to keep a gap (simple car-following).
///  2. Accelerate or brake toward that target speed.
///  3. Move along the lane; when crossing the planned point, snap onto it
///     and switch direction (turn or continue straight), then plan again.
///
/// Gridlock breaker: a car stopped for 2 s by other cars (e.g. two cars
/// nosing into the same junction) "ghosts" through cars for 1.2 s. It still
/// always stops for the rider.
class TrafficComponent extends Component {
  TrafficComponent({
    required this.planner,
    required this.spawns,
    required this.rider,
    required int seed,
  }) : _rng = math.Random(seed);

  final LanePlanner planner;
  final List<CarSpawn> spawns;

  /// Returns the rider position each frame (so cars yield to the player).
  final Vector2 Function() rider;
  final math.Random _rng;
  final List<CarComponent> cars = <CarComponent>[];

  static const double _lookAhead = 74;
  static const double _stopGap = 30;
  static const double _laneHalfWidth = 15;
  static const double _accel = 180;
  static const double _brake = 520;

  static const List<Color> _bodies = <Color>[
    Color(0xFF2B2F55),
    Color(0xFF3A2350),
    Color(0xFF1F3A4A),
    Color(0xFF4A2A2A),
    Color(0xFF2E3B2E),
    Color(0xFF39394A),
  ];

  @override
  Future<void> onLoad() async {
    for (final CarSpawn s in spawns) {
      final CarComponent car = CarComponent(
        position: s.position.clone(),
        heading: s.heading,
        cruiseSpeed: 120 + _rng.nextDouble() * 55,
        body: _bodies[_rng.nextInt(_bodies.length)],
        glow: GamePalette.neon[_rng.nextInt(GamePalette.neon.length)],
      );
      car.plan = planner.plan(car.position, car.heading, _rng);
      car.speed = car.cruiseSpeed * 0.6;
      cars.add(car);
    }
    await parent!.addAll(cars);
  }

  @override
  void update(double dt) {
    if (dt <= 0) return;
    final Vector2 riderPos = rider();
    for (final CarComponent car in cars) {
      double target = car.cruiseSpeed;
      bool blockedByCar = false;

      // Gap to rider.
      final double gapRider = _gapAhead(car, riderPos, 18);
      if (gapRider >= 0) target = math.min(target, _speedForGap(car, gapRider));

      // Gap to other cars.
      if (car.ghostTime <= 0) {
        for (final CarComponent other in cars) {
          if (identical(other, car)) continue;
          final double gap = _gapAhead(car, other.position, _laneHalfWidth);
          if (gap >= 0) {
            final double s = _speedForGap(car, gap);
            if (s < target) {
              target = s;
              blockedByCar = true;
            }
          }
        }
      } else {
        car.ghostTime -= dt;
      }

      if (car.speed < target) {
        car.speed = math.min(target, car.speed + _accel * dt);
      } else {
        car.speed = math.max(target, car.speed - _brake * dt);
      }

      if (car.speed < 5 && blockedByCar) {
        car.stuckTime += dt;
        if (car.stuckTime > 2) {
          car.ghostTime = 1.2;
          car.stuckTime = 0;
        }
      } else {
        car.stuckTime = 0;
      }

      _advance(car, car.speed * dt);
      car.updateVisual(dt);
    }
  }

  /// Distance ahead of [car] to [point] if it lies within the lane box in
  /// front, otherwise -1.
  double _gapAhead(CarComponent car, Vector2 point, double halfWidth) {
    final double rx = point.x - car.position.x;
    final double ry = point.y - car.position.y;
    final double forward = rx * car.heading.dx + ry * car.heading.dy;
    if (forward <= 0 || forward > _lookAhead) return -1;
    final double lateral = (rx * car.heading.dy - ry * car.heading.dx).abs();
    return lateral < halfWidth ? forward : -1;
  }

  double _speedForGap(CarComponent car, double gap) =>
      car.cruiseSpeed *
      ((gap - _stopGap) / (_lookAhead - _stopGap)).clamp(0.0, 1.0);

  /// Moves a car [distance] along its lane, applying turn decisions.
  void _advance(CarComponent car, double distance) {
    double remaining = distance;
    // A loop because a fast frame could cross a decision point and still
    // have distance left in the new direction.
    for (int guard = 0; guard < 4 && remaining > 0; guard++) {
      final LanePlan plan = car.plan ??= planner.plan(
        car.position,
        car.heading,
        _rng,
      );
      final Heading4 h = car.heading;
      final double along = h.horizontal ? car.position.x : car.position.y;
      final double toPoint = (plan.point - along) * h.sign;
      if (toPoint < 0) {
        // Plan is behind us (should not happen); re-plan from here.
        car.plan = planner.plan(car.position, h, _rng);
        continue;
      }
      if (remaining < toPoint) {
        car.position.add(Vector2(h.dx * remaining, h.dy * remaining));
        return;
      }
      // Reach the decision point exactly, then switch direction.
      if (h.horizontal) {
        car.position.x = plan.point;
      } else {
        car.position.y = plan.point;
      }
      remaining -= toPoint;
      car.heading = plan.next;
      car.plan = planner.plan(car.position, car.heading, _rng);
    }
  }
}
