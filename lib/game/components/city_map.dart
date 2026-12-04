import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../map/city_layout.dart';
import '../palette.dart';

/// Renders the [CityLayout].
///
/// The map is split into square chunks. Each chunk is recorded once into a
/// [ui.Picture] the first time it becomes visible and then replayed every
/// frame, so per-frame cost is one `drawPicture` per visible chunk (usually
/// 4–9) instead of thousands of individual tile draws. Pictures are vector
/// recordings, so they stay sharp at any device pixel ratio / camera zoom.
class CityMapComponent extends Component {
  CityMapComponent(this.layout) : super(priority: 0);

  final CityLayout layout;

  static const int chunkTiles = 8;
  static const double chunkSize = chunkTiles * CityLayout.tileSize;

  final Map<int, ui.Picture> _chunks = <int, ui.Picture>{};

  /// Visible world rectangle, supplied by the game each frame.
  Rect visibleRect = Rect.zero;

  int get _chunksX => (layout.width / chunkTiles).ceil();
  int get _chunksY => (layout.height / chunkTiles).ceil();

  @override
  void render(Canvas canvas) {
    // Inflate so chunks are recorded slightly before they scroll in.
    final Rect view = visibleRect.inflate(CityLayout.tileSize);
    final int x0 = math.max(0, (view.left / chunkSize).floor());
    final int y0 = math.max(0, (view.top / chunkSize).floor());
    final int x1 = math.min(_chunksX - 1, (view.right / chunkSize).floor());
    final int y1 = math.min(_chunksY - 1, (view.bottom / chunkSize).floor());

    for (int cy = y0; cy <= y1; cy++) {
      for (int cx = x0; cx <= x1; cx++) {
        final ui.Picture picture = _chunks[cy * _chunksX + cx] ??= _recordChunk(
          cx,
          cy,
        );
        canvas.save();
        canvas.translate(cx * chunkSize, cy * chunkSize);
        canvas.drawPicture(picture);
        canvas.restore();
      }
    }
  }

  @override
  void onRemove() {
    for (final ui.Picture p in _chunks.values) {
      p.dispose();
    }
    _chunks.clear();
    super.onRemove();
  }

  ui.Picture _recordChunk(int cx, int cy) {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    final Rect local = const Rect.fromLTWH(0, 0, chunkSize, chunkSize);
    canvas.clipRect(local);
    // Draw in world coordinates; the chunk offset is applied at replay.
    canvas.translate(-cx * chunkSize, -cy * chunkSize);
    final Rect world = Rect.fromLTWH(
      cx * chunkSize,
      cy * chunkSize,
      chunkSize,
      chunkSize,
    );
    _CityPainter(layout).paint(canvas, world);
    return recorder.endRecording();
  }
}

/// Stateless painter for a world-space rectangle of the city. Everything is
/// derived from the layout and per-tile hashes, so any chunk can be painted
/// independently and seams line up exactly.
class _CityPainter {
  _CityPainter(this.layout);

  final CityLayout layout;
  static const double t = CityLayout.tileSize;

  static double _hash(int x, int y, int salt) {
    final double v =
        math.sin(x * 12.9898 + y * 78.233 + salt * 37.719) * 43758.5453;
    return v - v.floorToDouble();
  }

  void paint(Canvas canvas, Rect world) {
    final int tx0 = math.max(0, (world.left / t).floor() - 1);
    final int ty0 = math.max(0, (world.top / t).floor() - 1);
    final int tx1 = math.min(layout.width - 1, (world.right / t).ceil());
    final int ty1 = math.min(layout.height - 1, (world.bottom / t).ceil());

    canvas.drawRect(world, Paint()..color = GamePalette.background);

    for (int y = ty0; y <= ty1; y++) {
      for (int x = tx0; x <= tx1; x++) {
        final Rect r = Rect.fromLTWH(x * t, y * t, t, t);
        switch (layout.tileAt(x, y)) {
          case TileType.road:
            _road(canvas, r, x, y);
          case TileType.sidewalk:
            _sidewalk(canvas, r, x, y);
          case TileType.alley:
            _alley(canvas, r, x, y);
          case TileType.park:
            _ground(canvas, r, GamePalette.park);
          case TileType.plaza:
            _plaza(canvas, r, x, y);
          case TileType.building:
            // Ground under buildings; rooftops drawn in a later pass.
            _ground(canvas, r, GamePalette.alley);
        }
      }
    }

    final Rect inflated = world.inflate(t * 2);
    _parkTrees(canvas, tx0, ty0, tx1, ty1);
    _plazaFeatures(canvas, inflated);

    // Shadows first so they fall under every rooftop.
    for (final Building b in layout.buildings) {
      final Rect r = _px(b.tiles);
      if (!r.inflate(t).overlaps(world)) continue;
      final double len = 6.0 + b.height * 5;
      canvas.drawRect(
        r.shift(Offset(len * 0.6, len)),
        Paint()..color = GamePalette.shadow,
      );
    }
    for (final Building b in layout.buildings) {
      final Rect r = _px(b.tiles);
      if (r.inflate(t).overlaps(world)) _building(canvas, r, b);
    }

    for (final Vector2 p in layout.streetLights) {
      if (!inflated.contains(Offset(p.x, p.y))) continue;
      _streetLight(canvas, Offset(p.x, p.y));
    }
  }

  Rect _px(Rect tiles) => Rect.fromLTWH(
    tiles.left * t,
    tiles.top * t,
    tiles.width * t,
    tiles.height * t,
  );

  void _ground(Canvas c, Rect r, Color color) =>
      c.drawRect(r, Paint()..color = color);

  void _road(Canvas c, Rect r, int x, int y) {
    c.drawRect(r, Paint()..color = GamePalette.asphalt);

    // Wet asphalt sheen: a few faint diagonal streaks.
    if (_hash(x, y, 1) > 0.55) {
      final double o = _hash(x, y, 2) * t;
      c.drawLine(
        Offset(r.left + o, r.top + 4),
        Offset(r.left + o - 10, r.bottom - 4),
        Paint()
          ..color = GamePalette.asphaltWet
          ..strokeWidth = 3,
      );
    }

    final bool v = CityLayout.isVerticalRoad(x);
    final bool h = CityLayout.isHorizontalRoad(y);
    final int mx = x % CityLayout.period;
    final int my = y % CityLayout.period;
    final Paint lane = Paint()
      ..color = GamePalette.laneMark.withValues(alpha: 0.7)
      ..strokeWidth = 2;
    final Paint zebra = Paint()
      ..color = GamePalette.crosswalk.withValues(alpha: 0.22);

    if (v && !h) {
      // Dashed centre line between the two lanes (right edge of lane 0).
      if (mx == 0) {
        c.drawLine(
          Offset(r.right, r.top + 10),
          Offset(r.right, r.top + 30),
          lane,
        );
      }
      // Crosswalk on the tiles touching an intersection.
      if (my == CityLayout.roadWidth || my == CityLayout.period - 1) {
        final double yy = my == CityLayout.roadWidth
            ? r.top + 4
            : r.bottom - 14;
        for (double sx = r.left + 4; sx < r.right - 4; sx += 9) {
          c.drawRect(Rect.fromLTWH(sx, yy, 5, 10), zebra);
        }
      }
    } else if (h && !v) {
      if (my == 0) {
        c.drawLine(
          Offset(r.left + 10, r.bottom),
          Offset(r.left + 30, r.bottom),
          lane,
        );
      }
      if (mx == CityLayout.roadWidth || mx == CityLayout.period - 1) {
        final double xx = mx == CityLayout.roadWidth
            ? r.left + 4
            : r.right - 14;
        for (double sy = r.top + 4; sy < r.bottom - 4; sy += 9) {
          c.drawRect(Rect.fromLTWH(xx, sy, 10, 5), zebra);
        }
      }
    } else if (v && h && mx == 0 && my == 0) {
      // Intersection: subtle neon box junction marking spanning 2x2 tiles.
      c.drawRect(
        Rect.fromLTWH(r.left + 8, r.top + 8, t * 2 - 16, t * 2 - 16),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = GamePalette.cyan.withValues(alpha: 0.12),
      );
    }
  }

  void _sidewalk(Canvas c, Rect r, int x, int y) {
    c.drawRect(r, Paint()..color = GamePalette.sidewalk);
    final Paint seam = Paint()
      ..color = GamePalette.sidewalkSeam
      ..strokeWidth = 1;
    c.drawLine(
      Offset(r.left + t / 2, r.top),
      Offset(r.left + t / 2, r.bottom),
      seam,
    );
    c.drawLine(
      Offset(r.left, r.top + t / 2),
      Offset(r.right, r.top + t / 2),
      seam,
    );

    // Glowing curb where the sidewalk meets the road.
    final Paint curb = Paint()
      ..color = GamePalette.cyan.withValues(alpha: 0.28)
      ..strokeWidth = 2;
    if (layout.tileAt(x - 1, y) == TileType.road) {
      c.drawLine(r.topLeft, r.bottomLeft, curb);
    }
    if (layout.tileAt(x + 1, y) == TileType.road) {
      c.drawLine(r.topRight, r.bottomRight, curb);
    }
    if (layout.tileAt(x, y - 1) == TileType.road) {
      c.drawLine(r.topLeft, r.topRight, curb);
    }
    if (layout.tileAt(x, y + 1) == TileType.road) {
      c.drawLine(r.bottomLeft, r.bottomRight, curb);
    }
  }

  void _alley(Canvas c, Rect r, int x, int y) {
    c.drawRect(r, Paint()..color = GamePalette.alley);
    if (_hash(x, y, 3) > 0.7) {
      // Neon-reflecting puddle.
      c.drawOval(
        Rect.fromCenter(
          center: r.center + Offset(_hash(x, y, 4) * 12 - 6, 0),
          width: 22,
          height: 10,
        ),
        Paint()..color = GamePalette.purple.withValues(alpha: 0.16),
      );
    }
  }

  void _plaza(Canvas c, Rect r, int x, int y) {
    c.drawRect(r, Paint()..color = GamePalette.plaza);
    final Paint tile = Paint()..color = GamePalette.plazaTile;
    if ((x + y).isEven) c.drawRect(r.deflate(3), tile);
  }

  void _parkTrees(Canvas c, int tx0, int ty0, int tx1, int ty1) {
    final Paint canopy = Paint()..color = GamePalette.parkTree;
    final Paint rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = GamePalette.teal.withValues(alpha: 0.35);
    for (int y = ty0; y <= ty1; y++) {
      for (int x = tx0; x <= tx1; x++) {
        if (layout.tileAt(x, y) != TileType.park) continue;
        if (_hash(x, y, 5) < 0.45) continue;
        final Offset center = Offset(
          (x + 0.25 + _hash(x, y, 6) * 0.5) * t,
          (y + 0.25 + _hash(x, y, 7) * 0.5) * t,
        );
        final double radius = 10 + _hash(x, y, 8) * 8;
        c.drawCircle(
          center + const Offset(4, 6),
          radius,
          Paint()..color = GamePalette.shadow,
        );
        c.drawCircle(center, radius, canopy);
        c.drawCircle(center, radius, rim);
      }
    }
  }

  /// Neon ring emblem in the middle of each plaza block.
  void _plazaFeatures(Canvas c, Rect area) {
    int i = 0;
    for (int by = 0; by < layout.blocksY; by++) {
      for (int bx = 0; bx < layout.blocksX; bx++, i++) {
        if (layout.blockKinds[i] != BlockKind.plaza) continue;
        final Offset center = Offset(
          (bx * CityLayout.period + CityLayout.roadWidth + 4) * t,
          (by * CityLayout.period + CityLayout.roadWidth + 4) * t,
        );
        if (!area.contains(center)) continue;
        final bool hq = bx == layout.blocksX ~/ 2 && by == layout.blocksY ~/ 2;
        final Color color = hq ? GamePalette.cyan : GamePalette.purple;
        c.drawCircle(
          center,
          t * 2.2,
          Paint()
            ..shader = ui.Gradient.radial(center, t * 2.2, <Color>[
              color.withValues(alpha: 0.22),
              color.withValues(alpha: 0),
            ]),
        );
        c.drawCircle(
          center,
          t * 1.4,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = color.withValues(alpha: 0.8),
        );
        c.drawCircle(
          center,
          t * 0.9,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = color.withValues(alpha: 0.4),
        );
        if (hq) {
          final TextPainter tp = TextPainter(
            text: const TextSpan(
              text: 'HQ',
              style: TextStyle(
                color: GamePalette.cyan,
                fontSize: 26,
                fontWeight: FontWeight.w800,
                letterSpacing: 4,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
          tp.dispose();
        }
      }
    }
  }

  void _building(Canvas c, Rect r, Building b) {
    final math.Random rng = math.Random(b.seed);
    final Color neon = b.neon;
    final Color roof = Color.lerp(const Color(0xFF151B3A), neon, 0.06)!;

    c.drawRect(
      r,
      Paint()
        ..shader = ui.Gradient.linear(r.topLeft, r.bottomRight, <Color>[
          Color.lerp(roof, const Color(0xFFFFFFFF), 0.04)!,
          roof,
        ]),
    );

    // Parapet: inset border.
    c.drawRect(
      r.deflate(5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFF0A0E22),
    );

    // Neon trim: soft wide stroke + crisp thin stroke (no blur filters, so
    // replay stays cheap).
    c.drawRect(
      r.deflate(1.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = neon.withValues(alpha: 0.14),
    );
    c.drawRect(
      r.deflate(1.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = neon.withValues(alpha: 0.85),
    );

    // Rooftop props.
    final Rect inner = r.deflate(12);
    final int props = 2 + rng.nextInt(4);
    for (int i = 0; i < props; i++) {
      final double w = 10 + rng.nextDouble() * 18;
      final double h = 8 + rng.nextDouble() * 14;
      final Offset o = Offset(
        inner.left + rng.nextDouble() * math.max(1, inner.width - w),
        inner.top + rng.nextDouble() * math.max(1, inner.height - h),
      );
      final Rect box = o & Size(w, h);
      c.drawRect(
        box.shift(const Offset(2, 3)),
        Paint()..color = const Color(0x66000000),
      );
      c.drawRect(box, Paint()..color = const Color(0xFF262E57));
      c.drawRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0xFF39437A),
      );
    }

    // Large rooftops get a helipad or a holo billboard.
    if (r.width >= t * 3 && r.height >= t * 3) {
      final Offset center = r.center;
      if (rng.nextBool()) {
        c.drawCircle(
          center,
          t * 0.8,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = GamePalette.amber.withValues(alpha: 0.6),
        );
        final Paint hp = Paint()
          ..color = GamePalette.amber.withValues(alpha: 0.7)
          ..strokeWidth = 3;
        c.drawLine(
          center + const Offset(-8, -10),
          center + const Offset(-8, 10),
          hp,
        );
        c.drawLine(
          center + const Offset(8, -10),
          center + const Offset(8, 10),
          hp,
        );
        c.drawLine(
          center + const Offset(-8, 0),
          center + const Offset(8, 0),
          hp,
        );
      } else {
        final Rect bill = Rect.fromCenter(
          center: center,
          width: r.width * 0.5,
          height: 10,
        );
        c.drawRect(
          bill.inflate(5),
          Paint()..color = neon.withValues(alpha: 0.12),
        );
        c.drawRect(bill, Paint()..color = neon.withValues(alpha: 0.75));
      }
    }

    // Antenna beacon.
    final Offset beacon = Offset(
      r.left + 10 + rng.nextDouble() * (r.width - 20),
      r.top + 10 + rng.nextDouble() * (r.height - 20),
    );
    c.drawCircle(
      beacon,
      6,
      Paint()..color = GamePalette.red.withValues(alpha: 0.18),
    );
    c.drawCircle(beacon, 2.2, Paint()..color = GamePalette.red);
  }

  void _streetLight(Canvas c, Offset p) {
    c.drawCircle(
      p,
      t * 1.5,
      Paint()
        ..shader = ui.Gradient.radial(p, t * 1.5, <Color>[
          GamePalette.amber.withValues(alpha: 0.16),
          GamePalette.amber.withValues(alpha: 0),
        ]),
    );
    c.drawCircle(p, 4, Paint()..color = const Color(0xFF0A0E22));
    c.drawCircle(p, 2.5, Paint()..color = GamePalette.amber);
  }
}
