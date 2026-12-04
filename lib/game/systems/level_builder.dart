import 'dart:math' as math;

import 'package:flame/extensions.dart';

import '../map/city_layout.dart';
import 'lane_planner.dart';

enum ObstacleKind { barrier, crates, oilSlick }

class ObstacleSpec {
  const ObstacleSpec(this.kind, this.position);

  final ObstacleKind kind;
  final Vector2 position;

  /// Solid obstacles block the rider; oil slicks only reduce grip.
  bool get solid => kind != ObstacleKind.oilSlick;
}

class CarSpawn {
  const CarSpawn(this.position, this.heading);

  final Vector2 position;
  final Heading4 heading;
}

/// Everything placed in the city for one run.
class LevelPlan {
  const LevelPlan({
    required this.coins,
    required this.obstacles,
    required this.cars,
    this.shard,
  });

  final List<Vector2> coins;
  final List<ObstacleSpec> obstacles;
  final List<CarSpawn> cars;

  /// Hidden data shard (tucked into an alley or park), if any.
  final Vector2? shard;
}

/// Deterministic placement of coins, obstacles, the hidden shard and
/// starting traffic. Pure logic: same inputs, same level.
///
/// Placement rules keep every run fair:
///  * nothing spawns on or next to the spawn point or a delivery stop;
///  * solid obstacles only go on sidewalks, plazas and parks (never in
///    one-tile alleys or on roads), and never next to each other, so they
///    can always be ridden around;
///  * cars start on straight lane tiles, spaced apart, away from the rider.
class LevelBuilder {
  LevelBuilder(this.layout) : _lanes = LanePlanner(layout);

  final CityLayout layout;
  final LanePlanner _lanes;

  static const int maxCars = 26;

  LevelPlan build({
    required int seed,
    required int coinTrails,
    required int obstacleCount,
    required double trafficDensity,
    required List<Vector2> reservedPoints,
    bool includeShard = false,
  }) {
    final math.Random rng = math.Random(seed);
    final Set<int> reserved = <int>{};
    final int w = layout.width;

    void reserveAround(Vector2 p, int radius) {
      final (int cx, int cy) = layout.tileOf(p);
      for (int y = cy - radius; y <= cy + radius; y++) {
        for (int x = cx - radius; x <= cx + radius; x++) {
          if (layout.inBounds(x, y)) reserved.add(y * w + x);
        }
      }
    }

    reserveAround(layout.spawnPoint, 2);
    for (final Vector2 p in reservedPoints) {
      reserveAround(p, 1);
    }

    (int, int) randomTile() =>
        (rng.nextInt(layout.width), rng.nextInt(layout.height));

    // Coins: short straight trails on walkable tiles.
    final List<Vector2> coins = <Vector2>[];
    final Set<int> coinTiles = <int>{};
    for (int trail = 0, guard = 0; trail < coinTrails && guard < 500; guard++) {
      final (int x0, int y0) = randomTile();
      if (layout.isSolid(x0, y0) || reserved.contains(y0 * w + x0)) continue;
      final bool horizontal = rng.nextBool();
      final int length = 3 + rng.nextInt(3);
      int placed = 0;
      for (int i = 0; i < length; i++) {
        final int x = horizontal ? x0 + i : x0;
        final int y = horizontal ? y0 : y0 + i;
        final int idx = y * w + x;
        if (layout.isSolid(x, y) ||
            reserved.contains(idx) ||
            coinTiles.contains(idx)) {
          break;
        }
        coinTiles.add(idx);
        coins.add(layout.tileCenter(x, y));
        placed++;
      }
      if (placed > 0) trail++;
    }

    // Obstacles.
    final List<ObstacleSpec> obstacles = <ObstacleSpec>[];
    final Set<int> obstacleTiles = <int>{};
    bool nearObstacle(int x, int y) {
      for (int dy = -1; dy <= 1; dy++) {
        for (int dx = -1; dx <= 1; dx++) {
          if (obstacleTiles.contains((y + dy) * w + (x + dx))) return true;
        }
      }
      return false;
    }

    for (int n = 0, guard = 0; n < obstacleCount && guard < 2000; guard++) {
      final (int x, int y) = randomTile();
      final int idx = y * w + x;
      if (reserved.contains(idx) || coinTiles.contains(idx)) continue;
      if (nearObstacle(x, y)) continue;
      final TileType tile = layout.tileAt(x, y);
      final ObstacleKind kind;
      if (tile == TileType.road && _lanes.laneDirectionAt(x, y) != null) {
        // Only slicks on roads: never block traffic lanes.
        if (rng.nextDouble() > 0.35) continue;
        kind = ObstacleKind.oilSlick;
      } else if (tile == TileType.sidewalk) {
        kind = rng.nextDouble() < 0.6
            ? ObstacleKind.barrier
            : ObstacleKind.oilSlick;
      } else if (tile == TileType.plaza || tile == TileType.park) {
        kind = ObstacleKind.crates;
      } else {
        continue;
      }
      obstacleTiles.add(idx);
      // Small jitter so lines of obstacles don't look grid-locked.
      final Vector2 pos = layout.tileCenter(x, y)
        ..add(Vector2(rng.nextDouble() * 10 - 5, rng.nextDouble() * 10 - 5));
      obstacles.add(ObstacleSpec(kind, pos));
      n++;
    }

    // Hidden shard: an alley or park tile well away from spawn.
    Vector2? shard;
    if (includeShard) {
      final Vector2 spawn = layout.spawnPoint;
      for (int guard = 0; guard < 3000; guard++) {
        final (int x, int y) = randomTile();
        final TileType tile = layout.tileAt(x, y);
        if (tile != TileType.alley && tile != TileType.park) continue;
        final int idx = y * w + x;
        if (reserved.contains(idx) ||
            coinTiles.contains(idx) ||
            obstacleTiles.contains(idx)) {
          continue;
        }
        final Vector2 p = layout.tileCenter(x, y);
        if (p.distanceTo(spawn) < CityLayout.tileSize * 12) continue;
        shard = p;
        break;
      }
    }

    // Cars on lane tiles, spaced out, not near the rider.
    final List<CarSpawn> cars = <CarSpawn>[];
    final int carCount = (maxCars * trafficDensity.clamp(0.0, 1.0)).round();
    final Vector2 spawn = layout.spawnPoint;
    for (int guard = 0; cars.length < carCount && guard < 4000; guard++) {
      final (int x, int y) = randomTile();
      final Heading4? dir = _lanes.laneDirectionAt(x, y);
      if (dir == null) continue;
      final Vector2 p = layout.tileCenter(x, y);
      if (p.distanceTo(spawn) < CityLayout.tileSize * 6) continue;
      if (cars.any(
        (CarSpawn c) => c.position.distanceTo(p) < CityLayout.tileSize * 2.5,
      )) {
        continue;
      }
      cars.add(CarSpawn(p, dir));
    }

    return LevelPlan(
      coins: coins,
      obstacles: obstacles,
      cars: cars,
      shard: shard,
    );
  }
}
