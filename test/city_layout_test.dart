import 'dart:collection';

import 'package:flutter_test/flutter_test.dart';
import 'package:the_last_delivery/game/map/city_layout.dart';

void main() {
  final CityLayout city = CityLayout.generate();

  test('generation is deterministic for a seed', () {
    final CityLayout again = CityLayout.generate();
    expect(again.buildings.length, city.buildings.length);
    for (int y = 0; y < city.height; y++) {
      for (int x = 0; x < city.width; x++) {
        expect(again.tileAt(x, y), city.tileAt(x, y));
      }
    }
  });

  test('spawn point is on a road and not solid', () {
    final p = city.spawnPoint;
    expect(city.tileAtWorld(p.x, p.y), TileType.road);
  });

  test('outside the map is solid', () {
    expect(city.isSolid(-1, 0), isTrue);
    expect(city.isSolid(city.width, 5), isTrue);
  });

  test('every walkable tile is reachable from spawn', () {
    // Flood fill over non-solid tiles; alleys/parks/plazas must all connect
    // to the street network so nothing (later: destinations, collectibles)
    // can be placed somewhere unreachable.
    final int w = city.width;
    final List<bool> seen = List<bool>.filled(w * city.height, false);
    final int sx = (city.spawnPoint.x / CityLayout.tileSize).floor();
    final int sy = (city.spawnPoint.y / CityLayout.tileSize).floor();
    final Queue<int> q = Queue<int>()..add(sy * w + sx);
    seen[sy * w + sx] = true;
    while (q.isNotEmpty) {
      final int i = q.removeFirst();
      final int x = i % w;
      final int y = i ~/ w;
      for (final (int dx, int dy) in <(int, int)>[
        (1, 0),
        (-1, 0),
        (0, 1),
        (0, -1),
      ]) {
        final int nx = x + dx;
        final int ny = y + dy;
        if (city.isSolid(nx, ny)) continue;
        final int ni = ny * w + nx;
        if (!seen[ni]) {
          seen[ni] = true;
          q.add(ni);
        }
      }
    }
    for (int y = 0; y < city.height; y++) {
      for (int x = 0; x < w; x++) {
        if (!city.isSolid(x, y)) {
          expect(seen[y * w + x], isTrue, reason: 'tile ($x,$y) unreachable');
        }
      }
    }
  });

  test('city has buildings and the centre block is the HQ plaza', () {
    expect(city.buildings, isNotEmpty);
    expect(city.districtAt(city.centerWorld), 'Dispatch Plaza');
    expect(city.districtAt(city.spawnPoint), 'Dispatch Plaza');
    final int c = city.width ~/ 2;
    expect(city.tileAt(c, c), TileType.plaza);
  });
}
