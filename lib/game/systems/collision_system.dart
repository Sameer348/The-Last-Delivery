import 'dart:math' as math;

import 'package:flame/components.dart';

import '../components/collectible.dart';
import '../components/destination.dart';
import '../components/obstacle.dart';
import '../components/player.dart';
import '../components/traffic.dart';

/// Game-level reactions to collisions (scoring, effects, haptics). The
/// game implements this; [CollisionSystem] handles the physical response.
abstract interface class CollisionEvents {
  void onCarCrash(CarComponent car, Vector2 at);
  void onObstacleBump(ObstacleComponent obstacle);
  void onCoin(CollectibleComponent coin);
  void onShard(CollectibleComponent shard);
  void onDestination(DestinationComponent destination);
}

/// Physical collision responses for the rider. Detection itself is done by
/// Flame's broad-phase (`HasCollisionDetection`): the rider has the only
/// active hitbox; cars, obstacles, pickups and beacons are passive, so
/// only rider-vs-world pairs are ever tested.
class CollisionSystem {
  CollisionSystem(this.events);

  final CollisionEvents events;

  /// Knock-back strength away from a car, plus a share of its velocity.
  static const double crashKnock = 230;
  static const double carVelocityTransfer = 0.8;

  void onStart(PlayerComponent player, PositionComponent other) {
    switch (other) {
      case CarComponent car:
        if (player.invulnerable) return;
        final Vector2 away = player.position - car.position;
        if (away.length2 < 1e-6) away.setValues(1, 0);
        away
          ..normalize()
          ..scale(crashKnock)
          ..addScaled(car.velocity, carVelocityTransfer);
        player.applyCrash(away);
        events.onCarCrash(car, player.position.clone());
      case ObstacleComponent obstacle when obstacle.solid:
        player.slowDown(0.4);
        _separate(player, obstacle);
        events.onObstacleBump(obstacle);
      case ObstacleComponent _:
        player.slickContacts++;
      case CollectibleComponent item:
        if (!item.collect()) return;
        if (item.kind == CollectibleKind.coin) {
          events.onCoin(item);
        } else {
          events.onShard(item);
        }
      case DestinationComponent destination:
        if (!destination.reached) events.onDestination(destination);
    }
  }

  void onContact(PlayerComponent player, PositionComponent other) {
    if (other is ObstacleComponent && other.solid) _separate(player, other);
  }

  void onEnd(PlayerComponent player, PositionComponent other) {
    if (other is ObstacleComponent && !other.solid) {
      player.slickContacts = math.max(0, player.slickContacts - 1);
    }
  }

  /// Pushes the rider out of a solid round obstacle.
  void _separate(PlayerComponent player, ObstacleComponent obstacle) {
    final Vector2 d = player.position - obstacle.position;
    double dist = d.length;
    if (dist < 1e-3) {
      d.setValues(1, 0);
      dist = 0;
    } else {
      d.scale(1 / dist);
    }
    final double overlap = PlayerComponent.hitRadius + obstacle.radius - dist;
    if (overlap > 0) player.pushOut(d..scale(overlap + 0.1));
  }
}
