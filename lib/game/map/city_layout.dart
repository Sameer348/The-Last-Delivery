import 'dart:math' as math;

import 'package:flame/extensions.dart';

import '../../models/mission.dart';
import '../palette.dart';

enum TileType { road, sidewalk, alley, building, park, plaza }

enum BlockKind { buildings, park, plaza }

/// A rooftop occupying a rectangle of tiles.
class Building {
  const Building({
    required this.tiles,
    required this.neon,
    required this.height,
    required this.seed,
  });

  /// Rectangle in tile coordinates (left, top, width, height).
  final Rect tiles;
  final Color neon;

  /// Visual height 1..4, used for drop-shadow length.
  final int height;
  final int seed;
}

/// The city grid: a pure-data description of Vesper City.
///
/// The city is a lattice of blocks. Along each axis the pattern repeats
/// every [period] tiles: two road tiles (a two-lane street) followed by an
/// 8-tile block. Each block has a one-tile sidewalk ring around a 6x6
/// interior that holds buildings (with walkable alleys), a park or a plaza.
///
/// Generation is deterministic for a given [seed], so the same city (and
/// the same mission destinations later on) appear every time.
class CityLayout {
  CityLayout._(
    this._tiles, {
    required this.blocksX,
    required this.blocksY,
    required this.seed,
    required this.buildings,
    required this.blockKinds,
    required this.streetLights,
  });

  factory CityLayout.generate({int blocks = 5, int seed = 2077}) {
    final int w = blocks * period + roadWidth;
    final int h = blocks * period + roadWidth;
    final List<TileType> tiles = List<TileType>.filled(w * h, TileType.road);
    final List<Building> buildings = <Building>[];
    final List<BlockKind> kinds = <BlockKind>[];
    final List<Vector2> lights = <Vector2>[];
    final math.Random rng = math.Random(seed);
    final int center = blocks ~/ 2;

    void set(int x, int y, TileType t) => tiles[y * w + x] = t;

    for (int by = 0; by < blocks; by++) {
      for (int bx = 0; bx < blocks; bx++) {
        final int ox = bx * period + roadWidth; // block origin (sidewalk)
        final int oy = by * period + roadWidth;

        // Sidewalk ring.
        for (int y = 0; y < blockSize; y++) {
          for (int x = 0; x < blockSize; x++) {
            set(ox + x, oy + y, TileType.sidewalk);
          }
        }

        // Street lights on the four sidewalk corners.
        for (final (int cx, int cy) in <(int, int)>[
          (0, 0),
          (blockSize - 1, 0),
          (0, blockSize - 1),
          (blockSize - 1, blockSize - 1),
        ]) {
          lights.add(
            Vector2((ox + cx + 0.5) * tileSize, (oy + cy + 0.5) * tileSize),
          );
        }

        final BlockKind kind;
        final double roll = rng.nextDouble();
        if (bx == center && by == center) {
          kind = BlockKind.plaza;
        } else if (roll < 0.14) {
          kind = BlockKind.park;
        } else if (roll < 0.2) {
          kind = BlockKind.plaza;
        } else {
          kind = BlockKind.buildings;
        }
        kinds.add(kind);

        final int ix = ox + 1; // interior origin
        final int iy = oy + 1;
        const int n = interiorSize;

        if (kind != BlockKind.buildings) {
          final TileType t = kind == BlockKind.park
              ? TileType.park
              : TileType.plaza;
          for (int y = 0; y < n; y++) {
            for (int x = 0; x < n; x++) {
              set(ix + x, iy + y, t);
            }
          }
          continue;
        }

        // Interior starts as alley; building footprints are stamped on top.
        for (int y = 0; y < n; y++) {
          for (int x = 0; x < n; x++) {
            set(ix + x, iy + y, TileType.alley);
          }
        }
        for (final Rect r in _footprints(rng.nextInt(4))) {
          final Rect abs = r.shift(Offset(ix.toDouble(), iy.toDouble()));
          buildings.add(
            Building(
              tiles: abs,
              neon: GamePalette.neon[rng.nextInt(GamePalette.neon.length)],
              height: 1 + rng.nextInt(4),
              seed: rng.nextInt(1 << 30),
            ),
          );
          for (int y = abs.top.toInt(); y < abs.bottom.toInt(); y++) {
            for (int x = abs.left.toInt(); x < abs.right.toInt(); x++) {
              set(x, y, TileType.building);
            }
          }
        }
      }
    }

    return CityLayout._(
      tiles,
      blocksX: blocks,
      blocksY: blocks,
      seed: seed,
      buildings: List<Building>.unmodifiable(buildings),
      blockKinds: List<BlockKind>.unmodifiable(kinds),
      streetLights: List<Vector2>.unmodifiable(lights),
    );
  }

  /// Building footprints inside a 6x6 interior for each layout variant.
  /// Uncovered interior tiles remain walkable alleys.
  static List<Rect> _footprints(int variant) => switch (variant) {
    0 => const <Rect>[Rect.fromLTWH(0, 0, 6, 6)], // tower
    1 => const <Rect>[
      Rect.fromLTWH(0, 0, 6, 2),
      Rect.fromLTWH(0, 3, 6, 3),
    ], // east-west alley
    2 => const <Rect>[
      Rect.fromLTWH(0, 0, 3, 6),
      Rect.fromLTWH(4, 0, 2, 6),
    ], // north-south alley
    _ => const <Rect>[
      Rect.fromLTWH(0, 0, 2, 3),
      Rect.fromLTWH(3, 0, 3, 3),
      Rect.fromLTWH(0, 4, 2, 2),
      Rect.fromLTWH(3, 4, 3, 2),
    ], // cross alleys
  };

  static const double tileSize = 48;
  static const int roadWidth = 2;
  static const int blockSize = 8;
  static const int interiorSize = blockSize - 2;
  static const int period = roadWidth + blockSize;

  final int blocksX;
  final int blocksY;
  final int seed;
  final List<TileType> _tiles;
  final List<Building> buildings;
  final List<BlockKind> blockKinds;
  final List<Vector2> streetLights;

  int get width => blocksX * period + roadWidth;
  int get height => blocksY * period + roadWidth;
  Vector2 get worldSize => Vector2(width * tileSize, height * tileSize);

  bool inBounds(int x, int y) => x >= 0 && y >= 0 && x < width && y < height;

  /// Tile at grid coordinate. Outside the map counts as a solid building so
  /// the city edge acts as a wall.
  TileType tileAt(int x, int y) =>
      inBounds(x, y) ? _tiles[y * width + x] : TileType.building;

  TileType tileAtWorld(double wx, double wy) =>
      tileAt((wx / tileSize).floor(), (wy / tileSize).floor());

  bool isSolid(int x, int y) => tileAt(x, y) == TileType.building;

  /// True if tile (x, y) lies on a north-south street.
  static bool isVerticalRoad(int x) => x % period < roadWidth;
  static bool isHorizontalRoad(int y) => y % period < roadWidth;

  /// Speed multiplier for the surface under a world point.
  double surfaceFactorAt(double wx, double wy) => switch (tileAtWorld(wx, wy)) {
    TileType.road => 1.0,
    TileType.sidewalk => 0.85,
    TileType.plaza => 0.85,
    TileType.alley => 0.8,
    TileType.park => 0.6,
    TileType.building => 0.0,
  };

  /// Player spawn: on the street just north of the central plaza (Dispatch
  /// HQ), facing east.
  Vector2 get spawnPoint {
    final int c = (blocksX ~/ 2) * period;
    return Vector2(
      (c + period / 2 + 1) * tileSize,
      (c + 1) * tileSize, // boundary between the two lanes
    );
  }

  double get spawnHeading => 0;

  /// Tile coordinate of the middle of one sidewalk of block (bx, by).
  /// Always a walkable sidewalk tile that touches a street.
  (int, int) addressTile(Address a) {
    final int bx = a.blockX.clamp(0, blocksX - 1);
    final int by = a.blockY.clamp(0, blocksY - 1);
    final int ox = bx * period + roadWidth;
    final int oy = by * period + roadWidth;
    const int mid = blockSize ~/ 2;
    return switch (a.side) {
      BlockSide.north => (ox + mid, oy),
      BlockSide.south => (ox + mid, oy + blockSize - 1),
      BlockSide.west => (ox, oy + mid),
      BlockSide.east => (ox + blockSize - 1, oy + mid),
    };
  }

  /// World-space centre of an [Address].
  Vector2 addressPoint(Address a) {
    final (int x, int y) = addressTile(a);
    return tileCenter(x, y);
  }

  Vector2 tileCenter(int x, int y) =>
      Vector2((x + 0.5) * tileSize, (y + 0.5) * tileSize);

  (int, int) tileOf(Vector2 p) =>
      ((p.x / tileSize).floor(), (p.y / tileSize).floor());

  Vector2 get centerWorld =>
      Vector2(width * tileSize / 2, height * tileSize / 2);

  /// Human-readable district for a world position (for the HUD).
  String districtAt(Vector2 p) {
    final Vector2 c = centerWorld;
    final double dx = p.x - c.x;
    final double dy = p.y - c.y;
    // Covers the HQ block plus its surrounding streets.
    const double hub = (blockSize / 2 + roadWidth) * tileSize;
    if (dx.abs() < hub && dy.abs() < hub) return 'Dispatch Plaza';
    if (dy < 0) return dx < 0 ? 'Chrome Heights' : 'Lantern Row';
    return dx < 0 ? 'Rust Docks' : 'Spire District';
  }
}
