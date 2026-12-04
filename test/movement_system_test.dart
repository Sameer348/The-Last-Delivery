import 'dart:math' as math;

import 'package:flame/extensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_last_delivery/game/components/bicycle.dart';
import 'package:the_last_delivery/game/map/city_layout.dart';
import 'package:the_last_delivery/game/systems/movement_system.dart';

void main() {
  final CityLayout city = CityLayout.generate();
  final MovementSystem system = MovementSystem(layout: city);
  const BikeStats bike = BikeStats.streetRunner;
  const double dt = 1 / 60;
  const double t = CityLayout.tileSize;

  RiderState spawn() =>
      RiderState(position: city.spawnPoint.clone(), heading: 0);

  void run(RiderState s, Vector2 input, double seconds) {
    for (int i = 0; i < (seconds / dt).round(); i++) {
      system.step(s, input, bike, dt);
    }
  }

  test('accelerates toward max speed with full throttle', () {
    final RiderState s = spawn();
    run(s, Vector2(1, 0), 0.5);
    expect(s.speed, greaterThan(100));
    expect(s.speed, lessThanOrEqualTo(bike.maxSpeed));
    expect(s.position.x, greaterThan(city.spawnPoint.x));
  });

  test('joystick inside the dead zone does nothing', () {
    final RiderState s = spawn();
    run(s, Vector2(0.05, 0.05), 1);
    expect(s.speed, 0);
    expect(s.position, city.spawnPoint);
  });

  test('coasts to a stop when input is released', () {
    final RiderState s = spawn();
    run(s, Vector2(1, 0), 1);
    run(s, Vector2.zero(), 3);
    expect(s.speed, 0);
  });

  test('turning is rate-limited, not instant', () {
    final RiderState s = spawn();
    system.step(s, Vector2(0, 1), bike, dt); // ask to face south
    expect(s.heading, greaterThan(0));
    expect(s.heading, lessThan(math.pi / 2));
    run(s, Vector2(0, 1), 1);
    expect(s.heading, closeTo(math.pi / 2, 0.01));
  });

  test('wrapAngle keeps angles in (-pi, pi]', () {
    expect(
      MovementSystem.wrapAngle(3 * math.pi),
      closeTo(math.pi, 1e-9).or(closeTo(-math.pi, 1e-9)),
    );
    expect(MovementSystem.wrapAngle(-math.pi / 2), closeTo(-math.pi / 2, 1e-9));
    expect(MovementSystem.wrapAngle(2 * math.pi + 0.1), closeTo(0.1, 1e-9));
  });

  test('buildings block movement and the rider never enters a solid tile', () {
    // Find a building and ride straight into it from the left.
    final Building b = city.buildings.first;
    final double y = (b.tiles.top + 0.5) * t;
    final RiderState s = RiderState(
      position: Vector2(b.tiles.left * t - t * 0.5, y),
      heading: 0,
    );
    // The tile left of a building is alley or sidewalk: walkable.
    expect(
      city.isSolid(b.tiles.left.toInt() - 1, b.tiles.top.toInt()),
      isFalse,
    );

    MovementResult? last;
    for (int i = 0; i < 120; i++) {
      last = system.step(s, Vector2(1, 0), bike, dt);
      expect(
        s.position.x + system.halfExtent,
        lessThanOrEqualTo(b.tiles.left * t),
      );
    }
    expect(last!.hitWall, isTrue);
    expect(s.speed, lessThan(1));
  });

  test('slides along a wall when hitting it at an angle', () {
    final Building b = city.buildings.first;
    final RiderState s = RiderState(
      position: Vector2(
        b.tiles.left * t - system.halfExtent - 0.5,
        (b.tiles.top + 0.5) * t,
      ),
      heading: 0,
      speed: 150,
    );
    final double startY = s.position.y;
    // Push diagonally into the wall (east) and down (south).
    run(s, Vector2(0.7, 0.7), 1.0);
    expect(
      s.position.y,
      greaterThan(startY + 100),
    ); // sticky walls managed ~12 px
    expect(
      s.position.x + system.halfExtent,
      lessThanOrEqualTo(b.tiles.left * t),
    );
  });

  test('parks are slower than roads', () {
    expect(city.surfaceFactorAt(city.spawnPoint.x, city.spawnPoint.y), 1.0);
    // Locate any park tile.
    for (int y = 0; y < city.height; y++) {
      for (int x = 0; x < city.width; x++) {
        if (city.tileAt(x, y) == TileType.park) {
          expect(
            city.surfaceFactorAt((x + 0.5) * t, (y + 0.5) * t),
            lessThan(1.0),
          );
          return;
        }
      }
    }
  });
}

extension on Matcher {
  Matcher or(Matcher other) => anyOf(this, other);
}
