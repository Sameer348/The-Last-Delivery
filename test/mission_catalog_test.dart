import 'package:flame/extensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_last_delivery/game/components/bicycle.dart';
import 'package:the_last_delivery/game/map/city_layout.dart';
import 'package:the_last_delivery/game/systems/level_builder.dart';
import 'package:the_last_delivery/game/systems/route_finder.dart';
import 'package:the_last_delivery/models/mission.dart';

void main() {
  final CityLayout city = CityLayout.generate();
  final RouteFinder routes = RouteFinder(city);

  test('catalog ids are unique and indices are the story order', () {
    final List<Mission> all = MissionCatalog.all;
    expect(all.map((Mission m) => m.id).toSet(), hasLength(all.length));
    for (int i = 0; i < all.length; i++) {
      expect(all[i].index, i);
      expect(MissionCatalog.byId(all[i].id), same(all[i]));
    }
    expect(MissionCatalog.byId('nope'), isNull);
  });

  test('every stop is a walkable sidewalk next to a street', () {
    for (final Mission m in MissionCatalog.all) {
      for (final MissionStop s in m.stops) {
        final (int x, int y) = city.addressTile(s.address);
        expect(
          city.tileAt(x, y),
          TileType.sidewalk,
          reason: '${m.id} ${s.label}',
        );
        final bool touchesRoad = <(int, int)>[(1, 0), (-1, 0), (0, 1), (0, -1)]
            .any(
              ((int, int) d) =>
                  city.tileAt(x + d.$1, y + d.$2) == TileType.road,
            );
        expect(touchesRoad, isTrue, reason: '${m.id} ${s.label}');
      }
    }
  });

  test('every mission is finishable in time along real streets', () {
    // Assume the rider averages 60% of top speed (turns, traffic) on the
    // slowest bike in the garage.
    final double slowest = BikeStats.all
        .map((BikeStats b) => b.maxSpeed)
        .reduce((double a, double b) => a < b ? a : b);
    final double avgSpeed = slowest * 0.6;
    for (final Mission m in MissionCatalog.all) {
      Vector2 from = city.spawnPoint;
      double length = 0;
      for (final MissionStop s in m.stops) {
        final Vector2 to = city.addressPoint(s.address);
        final List<Vector2> r = routes.find(from, to);
        expect(r, isNotEmpty, reason: '${m.id}: no route to ${s.label}');
        length += RouteFinder.lengthOf(r);
        from = to;
      }
      final double needed = length / avgSpeed;
      expect(
        needed,
        lessThan(m.timeLimit),
        reason:
            '${m.id}: needs ${needed.toStringAsFixed(1)}s of ${m.timeLimit}s',
      );
      // ...but not trivial either (the first shift is a gentle tutorial).
      expect(
        needed,
        greaterThan(m.timeLimit * 0.1),
        reason: '${m.id} too easy',
      );
    }
  });

  test('levels are deterministic and fair', () {
    final LevelBuilder builder = LevelBuilder(city);
    for (final Mission m in MissionCatalog.all) {
      final List<Vector2> stops = <Vector2>[
        for (final MissionStop s in m.stops) city.addressPoint(s.address),
      ];
      LevelPlan build() => builder.build(
        seed: m.seed,
        coinTrails: m.coinTrails,
        obstacleCount: m.obstacleCount,
        trafficDensity: m.trafficDensity,
        reservedPoints: stops,
        includeShard: true,
      );
      final LevelPlan a = build();
      final LevelPlan b = build();
      expect(a.coins, b.coins);
      expect(
        a.obstacles.map((ObstacleSpec o) => o.position).toList(),
        b.obstacles.map((ObstacleSpec o) => o.position).toList(),
      );

      expect(a.obstacles, hasLength(m.obstacleCount), reason: m.id);
      for (final ObstacleSpec o in a.obstacles) {
        final TileType t = city.tileAtWorld(o.position.x, o.position.y);
        if (o.solid) {
          expect(
            t,
            isNot(anyOf(TileType.road, TileType.alley, TileType.building)),
            reason: '${m.id}: solid obstacle on $t',
          );
        }
        for (final Vector2 s in stops) {
          expect(
            o.position.distanceTo(s),
            greaterThan(CityLayout.tileSize),
            reason: '${m.id}: obstacle on a stop',
          );
        }
      }
      expect(a.shard, isNotNull, reason: m.id);
      expect(routes.find(city.spawnPoint, a.shard!), isNotEmpty);
      for (final CarSpawn c in a.cars) {
        expect(city.tileAtWorld(c.position.x, c.position.y), TileType.road);
      }
    }
  });
}
