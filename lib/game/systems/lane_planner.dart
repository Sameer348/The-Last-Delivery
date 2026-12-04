import 'dart:math' as math;

import 'package:flame/extensions.dart';

import '../map/city_layout.dart';

/// The four directions cars can drive in (screen space: y grows south).
enum Heading4 {
  east(1, 0),
  south(0, 1),
  west(-1, 0),
  north(0, -1);

  const Heading4(this.dx, this.dy);
  final int dx;
  final int dy;

  bool get horizontal => dy == 0;
  double get angle => math.atan2(dy.toDouble(), dx.toDouble());

  /// +1 when travelling toward larger coordinates (east / south).
  int get sign => horizontal ? dx : dy;
}

/// What a car does at the next intersection: keep driving until its
/// along-axis coordinate reaches [point], then switch to [next].
class LanePlan {
  const LanePlan(this.point, this.next);

  final double point;
  final Heading4 next;
}

/// Right-hand traffic rules for the city grid.
///
/// Every street is two tiles wide; each tile is one lane:
///  * north-south streets: the west tile carries southbound traffic, the
///    east tile northbound;
///  * east-west streets: the north tile carries westbound traffic, the
///    south tile eastbound.
///
/// Turning is done by driving straight until the car reaches the centre of
/// the lane it is turning into, then switching direction. Because the
/// lanes are laid out for right-hand traffic, right turns are naturally
/// tight and left turns cross the junction, and the car always ends up in
/// the correct lane for its new direction.
class LanePlanner {
  LanePlanner(this.layout);

  final CityLayout layout;
  static const double t = CityLayout.tileSize;
  static const int p = CityLayout.period;

  /// Centre coordinate (on the perpendicular axis) of the lane for [dir] on
  /// the street whose first tile index is [roadBase].
  static double laneCenter(int roadBase, Heading4 dir) =>
      (roadBase + (dir == Heading4.south || dir == Heading4.west ? 0.5 : 1.5)) *
      t;

  /// Lane direction for a straight road tile, or null for non-lane tiles
  /// (intersections, sidewalks, buildings...).
  Heading4? laneDirectionAt(int x, int y) {
    if (layout.tileAt(x, y) != TileType.road) return null;
    final bool v = CityLayout.isVerticalRoad(x);
    final bool h = CityLayout.isHorizontalRoad(y);
    if (v == h) return null; // intersection
    if (v) return x % p == 0 ? Heading4.south : Heading4.north;
    return y % p == 0 ? Heading4.west : Heading4.east;
  }

  int get _roadsX => layout.blocksX; // index of the last vertical road
  int get _roadsY => layout.blocksY;

  /// Plans the next intersection for a car at [pos] heading [dir].
  LanePlan plan(Vector2 pos, Heading4 dir, math.Random rng) {
    final double along = dir.horizontal ? pos.x : pos.y;
    final double across = dir.horizontal ? pos.y : pos.x;
    final int lastRoad = dir.horizontal ? _roadsX : _roadsY;
    // Index of the street the car is currently on (perpendicular axis).
    final int current = ((across / t).floor()) ~/ p;
    final int currentMax = dir.horizontal ? _roadsY : _roadsX;

    // Next crossing street ahead of the car (entry edge strictly ahead).
    int k;
    if (dir.sign > 0) {
      k = 0;
      while (k <= lastRoad && k * p * t <= along + 1e-3) {
        k++;
      }
    } else {
      k = lastRoad;
      while (k >= 0 && (k * p + CityLayout.roadWidth) * t >= along - 1e-3) {
        k--;
      }
    }
    k = k.clamp(0, lastRoad);
    final int base = k * p;

    // Valid options at this crossing.
    final bool straightOk = dir.sign > 0 ? k < lastRoad : k > 0;
    final (Heading4 lo, Heading4 hi) = dir.horizontal
        ? (Heading4.north, Heading4.south)
        : (Heading4.west, Heading4.east);
    final bool loOk = current > 0;
    final bool hiOk = current < currentMax;

    final List<(Heading4, double)> options = <(Heading4, double)>[
      if (straightOk) (dir, 0.5),
      if (loOk) (lo, 0.25),
      if (hiOk) (hi, 0.25),
    ];
    double total = 0;
    for (final (_, double w) in options) {
      total += w;
    }
    double roll = rng.nextDouble() * total;
    Heading4 choice = options.first.$1;
    for (final (Heading4 d, double w) in options) {
      if (roll < w) {
        choice = d;
        break;
      }
      roll -= w;
    }

    if (choice == dir) {
      final double exit = dir.sign > 0
          ? (base + CityLayout.roadWidth) * t
          : base * t;
      return LanePlan(exit, dir);
    }
    return LanePlan(laneCenter(base, choice), choice);
  }
}
