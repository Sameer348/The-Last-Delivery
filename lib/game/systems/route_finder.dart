import 'dart:typed_data';

import 'package:flame/extensions.dart';

import '../map/city_layout.dart';

/// Shortest-path GPS for the rider (Dijkstra on the tile grid).
///
/// Tile costs prefer streets over sidewalks, alleys and parks, matching the
/// bike's surface speed factors, so the suggested route is also roughly the
/// fastest one. The grid is ~2,700 tiles, so a full search takes well under
/// a millisecond; the game re-runs it a few times per second.
class RouteFinder {
  RouteFinder(this.layout)
    : _cost = Float64List(layout.width * layout.height),
      _prev = Int32List(layout.width * layout.height),
      _heap = _MinHeap(layout.width * layout.height * 4);

  final CityLayout layout;
  final Float64List _cost;
  final Int32List _prev;
  final _MinHeap _heap;

  static double tileCost(TileType t) => switch (t) {
    TileType.road => 1.0,
    TileType.sidewalk => 1.15,
    TileType.plaza => 1.2,
    TileType.alley => 1.3,
    TileType.park => 1.7,
    TileType.building => double.infinity,
  };

  /// Route from [from] to [to] as world points: the start position, the
  /// centres of tiles where the route changes direction, and [to].
  /// Returns an empty list if [to] cannot be reached.
  List<Vector2> find(Vector2 from, Vector2 to) {
    final int w = layout.width;
    final (int sx, int sy) = layout.tileOf(from);
    final (int gx, int gy) = layout.tileOf(to);
    if (!layout.inBounds(sx, sy) || !layout.inBounds(gx, gy)) {
      return const <Vector2>[];
    }
    if (layout.isSolid(gx, gy)) return const <Vector2>[];

    final int start = sy * w + sx;
    final int goal = gy * w + gx;
    _cost.fillRange(0, _cost.length, double.infinity);
    _prev.fillRange(0, _prev.length, -1);
    _heap.clear();
    _cost[start] = 0;
    _heap.push(0, start);

    const List<(int, int)> dirs = <(int, int)>[
      (1, 0),
      (-1, 0),
      (0, 1),
      (0, -1),
    ];
    while (_heap.isNotEmpty) {
      final double c = _heap.peekKey;
      final int i = _heap.pop();
      if (c > _cost[i]) continue; // stale entry
      if (i == goal) break;
      final int x = i % w;
      final int y = i ~/ w;
      for (final (int dx, int dy) in dirs) {
        final int nx = x + dx;
        final int ny = y + dy;
        if (!layout.inBounds(nx, ny)) continue;
        final double step = tileCost(layout.tileAt(nx, ny));
        if (step == double.infinity) continue;
        final int ni = ny * w + nx;
        final double nc = c + step;
        if (nc < _cost[ni]) {
          _cost[ni] = nc;
          _prev[ni] = i;
          _heap.push(nc, ni);
        }
      }
    }
    if (_cost[goal] == double.infinity) return const <Vector2>[];

    // Walk back, then keep only the corners.
    final List<int> tiles = <int>[];
    for (int i = goal; i != -1; i = _prev[i]) {
      tiles.add(i);
    }
    final List<Vector2> out = <Vector2>[from.clone()];
    final List<int> path = tiles.reversed.toList();
    for (int k = 1; k < path.length - 1; k++) {
      final int a = path[k - 1], b = path[k], c = path[k + 1];
      final bool straight =
          (b - a) == (c - b); // same step direction (index delta)
      if (!straight) out.add(layout.tileCenter(b % w, b ~/ w));
    }
    out.add(to.clone());
    return out;
  }

  /// Total polyline length of a route in world pixels.
  static double lengthOf(List<Vector2> route) {
    double total = 0;
    for (int i = 1; i < route.length; i++) {
      total += route[i].distanceTo(route[i - 1]);
    }
    return total;
  }
}

/// Minimal binary min-heap of (double key, int value), preallocated.
class _MinHeap {
  _MinHeap(int capacity)
    : _keys = Float64List(capacity),
      _vals = Int32List(capacity);

  Float64List _keys;
  Int32List _vals;
  int _size = 0;

  bool get isNotEmpty => _size > 0;
  double get peekKey => _keys[0];
  void clear() => _size = 0;

  void push(double key, int value) {
    if (_size == _keys.length) _grow();
    int i = _size++;
    while (i > 0) {
      final int parent = (i - 1) >> 1;
      if (_keys[parent] <= key) break;
      _keys[i] = _keys[parent];
      _vals[i] = _vals[parent];
      i = parent;
    }
    _keys[i] = key;
    _vals[i] = value;
  }

  int pop() {
    final int top = _vals[0];
    final double lastKey = _keys[--_size];
    final int lastVal = _vals[_size];
    int i = 0;
    while (true) {
      final int l = 2 * i + 1;
      if (l >= _size) break;
      final int r = l + 1;
      final int m = (r < _size && _keys[r] < _keys[l]) ? r : l;
      if (_keys[m] >= lastKey) break;
      _keys[i] = _keys[m];
      _vals[i] = _vals[m];
      i = m;
    }
    _keys[i] = lastKey;
    _vals[i] = lastVal;
    return top;
  }

  void _grow() {
    final Float64List k = Float64List(_keys.length * 2)..setAll(0, _keys);
    final Int32List v = Int32List(_vals.length * 2)..setAll(0, _vals);
    _keys = k;
    _vals = v;
  }
}
