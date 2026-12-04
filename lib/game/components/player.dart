import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../input/player_input.dart';
import '../palette.dart';
import '../systems/collision_system.dart';
import '../systems/movement_system.dart';
import 'bicycle.dart';

/// The courier: rider + bicycle. Owns the kinematic [RiderState] and steps
/// it through the [MovementSystem] each frame using [PlayerInput].
class PlayerComponent extends PositionComponent with CollisionCallbacks {
  PlayerComponent({
    required this.movement,
    required this.input,
    required this.stats,
    required Vector2 spawn,
    double heading = 0,
  }) : state = RiderState(position: spawn.clone(), heading: heading),
       _spawn = spawn.clone(),
       _spawnHeading = heading,
       super(
         position: spawn.clone(),
         size: Vector2(36, 22),
         anchor: Anchor.center,
         angle: heading,
         priority: 10,
       );

  final MovementSystem movement;
  final PlayerInput input;
  final BikeStats stats;
  final RiderState state;
  final Vector2 _spawn;
  final double _spawnHeading;

  late final BicycleComponent _bike;

  /// Seconds remaining of the "bump" flash after hitting a wall.
  double _bumpFlash = 0;

  /// Called when the rider hits a wall hard enough to notice (haptics).
  void Function(double impact)? onBump;

  /// Collision responses (cars, obstacles, pickups, destinations).
  CollisionSystem? collisions;

  /// False during the mission briefing/countdown and after the mission
  /// ends: the rider coasts but ignores steering.
  bool controlsEnabled = true;

  /// Seconds of lost control after a crash.
  double _stun = 0;

  /// Seconds of crash immunity remaining (rider blinks).
  double _invulnerable = 0;

  /// Knock-back velocity from a crash, decays quickly.
  final Vector2 _knock = Vector2.zero();

  /// Number of oil slicks currently touched.
  int slickContacts = 0;

  /// Frames in which the rider reached the paint pass (used by tests to
  /// prove nothing earlier in the world aborts rendering).
  @visibleForTesting
  int renderedFrames = 0;

  static const double hitRadius = 10;
  static final Vector2 _noInput = Vector2.zero();

  double get speed => state.speed;
  bool get invulnerable => _invulnerable > 0;

  @override
  Future<void> onLoad() async {
    _bike = BicycleComponent(stats: stats)
      ..position = size / 2
      ..priority = 0;
    add(_bike);
    add(_RiderSprite(size: size));
    add(
      CircleHitbox(
        radius: hitRadius,
        position: size / 2,
        anchor: Anchor.center,
      ),
    );
  }

  @override
  void update(double dt) {
    final bool canSteer = controlsEnabled && _stun <= 0;
    final MovementResult result = movement.step(
      state,
      canSteer ? input.direction : _noInput,
      stats,
      dt,
      surfaceMultiplier: slickContacts > 0 ? 0.55 : 1,
    );

    // Crash knock-back, resolved against walls like normal movement.
    if (_knock.length2 > 1) {
      final Vector2 delta = _knock * dt;
      movement.resolve(state.position, delta);
      _knock.scale(math.exp(-7 * dt));
    }
    if (_stun > 0) _stun -= dt;
    if (_invulnerable > 0) _invulnerable -= dt;

    position.setFrom(state.position);
    angle = state.heading;
    _bike.speed = state.speed;

    if (result.hitWall && result.impact > 60) {
      _bumpFlash = 0.25;
      onBump?.call(result.impact);
    }
    if (_bumpFlash > 0) _bumpFlash -= dt;
    super.update(dt);
  }

  /// Crash response: stop, get knocked back by [impulse] (px/s), lose
  /// control for [stun] seconds and become immune for [immunity] seconds.
  void applyCrash(
    Vector2 impulse, {
    double stun = 0.45,
    double immunity = 1.4,
  }) {
    state.speed = 0;
    _knock.setFrom(impulse);
    _stun = stun;
    _invulnerable = immunity;
    _bumpFlash = 0.35;
  }

  /// Moves the rider by [delta] without passing through walls (used to
  /// push the rider out of solid obstacles).
  void pushOut(Vector2 delta) {
    movement.resolve(state.position, delta);
    position.setFrom(state.position);
  }

  void slowDown(double factor) => state.speed *= factor;

  @override
  void onCollisionStart(
    Set<Vector2> intersectionPoints,
    PositionComponent other,
  ) {
    super.onCollisionStart(intersectionPoints, other);
    collisions?.onStart(this, other);
  }

  @override
  void onCollision(Set<Vector2> intersectionPoints, PositionComponent other) {
    super.onCollision(intersectionPoints, other);
    collisions?.onContact(this, other);
  }

  @override
  void onCollisionEnd(PositionComponent other) {
    super.onCollisionEnd(other);
    collisions?.onEnd(this, other);
  }

  /// Blinks while immune after a crash.
  @override
  void renderTree(Canvas canvas) {
    renderedFrames++;
    if (_invulnerable > 0 && (_invulnerable * 12).floor().isOdd) return;
    super.renderTree(canvas);
  }

  /// Puts the rider back at the spawn point, stationary.
  void respawn() {
    state.position.setFrom(_spawn);
    state.heading = _spawnHeading;
    state.speed = 0;
    _knock.setZero();
    _stun = 0;
    _invulnerable = 0;
    position.setFrom(_spawn);
    angle = _spawnHeading;
  }

  @override
  void render(Canvas canvas) {
    // Ground shadow under bike + rider.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.x / 2 + 2, size.y / 2 + 3),
        width: size.x,
        height: 14,
      ),
      Paint()..color = const Color(0x80000000),
    );
  }
}

/// The courier drawn above the bike (higher priority child). Faces +x.
class _RiderSprite extends PositionComponent with ParentIsA<PlayerComponent> {
  _RiderSprite({required Vector2 size}) : super(size: size, priority: 1);

  @override
  void render(Canvas canvas) {
    final double cy = size.y / 2;
    final Color accent = parent._bumpFlash > 0
        ? GamePalette.red
        : GamePalette.purple;

    // Delivery backpack box over the rear wheel.
    final Rect box = Rect.fromCenter(
      center: Offset(9, cy),
      width: 13,
      height: 14,
    );
    canvas.drawRect(box, Paint()..color = const Color(0xFF1A0B33));
    canvas.drawRect(
      box,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = accent,
    );
    canvas.drawLine(
      Offset(box.left, cy),
      Offset(box.right, cy),
      Paint()
        ..color = GamePalette.magenta
        ..strokeWidth = 1.4,
    );

    // Shoulders / torso.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(19, cy), width: 10, height: 18),
      Paint()..color = const Color(0xFF2A3263),
    );
    // Arms reaching to the handlebar.
    final Paint arm = Paint()
      ..color = const Color(0xFF2A3263)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(20, cy - 7), Offset(29, cy - 6), arm);
    canvas.drawLine(Offset(20, cy + 7), Offset(29, cy + 6), arm);

    // Helmet with neon visor glow.
    canvas.drawCircle(
      Offset(21, cy),
      7,
      Paint()..color = GamePalette.cyan.withValues(alpha: 0.25),
    );
    canvas.drawCircle(
      Offset(21, cy),
      5.2,
      Paint()..color = const Color(0xFF0E1430),
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset(21, cy), radius: 5.2),
      -0.9,
      1.8,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = GamePalette.cyan,
    );
  }
}
