import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/components.dart';

/// Screen-space rain streaks drawn above the world (add to the camera
/// viewport). Three depth layers; nearer drops are longer, faster and
/// brighter. Drops drift against camera movement (parallax) so the rain
/// feels like it falls through the scene rather than being painted on
/// the glass. Each layer is a single `drawRawPoints` call.
class RainStreaks extends Component {
  RainStreaks({
    required this.viewSize,
    required this.cameraPosition,
    required this.cameraZoom,
    this.count = 150,
    int seed = 7,
  }) : _rng = math.Random(seed),
       super(priority: 50);

  final Vector2 Function() viewSize;
  final Vector2 Function() cameraPosition;
  final double Function() cameraZoom;
  final int count;
  final math.Random _rng;

  /// 0..1 multiplier on visible drops (e.g. lighter rain in menus).
  double intensity = 1;

  /// Wind slant (x per unit of fall).
  static const double _wind = 0.2;
  static const List<double> _depthSpeed = <double>[520, 760, 1050];
  static const List<double> _depthLength = <double>[9, 15, 23];
  static const List<double> _depthParallax = <double>[0.35, 0.6, 0.9];
  static const List<Color> _depthColor = <Color>[
    Color(0x339FD8FF),
    Color(0x4DB6E4FF),
    Color(0x73D2F1FF),
  ];

  late final Float32List _x = Float32List(count);
  late final Float32List _y = Float32List(count);
  late final Uint8List _depth = Uint8List(count);
  late final Float32List _speedJitter = Float32List(count);
  late final List<Float32List> _lines = <Float32List>[
    for (int d = 0; d < 3; d++) Float32List(count * 4),
  ];
  final List<Paint> _paints = <Paint>[
    for (int d = 0; d < 3; d++)
      Paint()
        ..color = _depthColor[d]
        ..strokeWidth = 1.0 + d * 0.5
        ..strokeCap = StrokeCap.round,
  ];
  Vector2? _lastCam;
  bool _seeded = false;

  void _seed(Vector2 size) {
    for (int i = 0; i < count; i++) {
      _x[i] = _rng.nextDouble() * size.x;
      _y[i] = _rng.nextDouble() * size.y;
      final double r = _rng.nextDouble();
      _depth[i] = r < 0.5 ? 0 : (r < 0.82 ? 1 : 2);
      _speedJitter[i] = 0.8 + _rng.nextDouble() * 0.4;
    }
    _seeded = true;
  }

  @override
  void update(double dt) {
    final Vector2 size = viewSize();
    if (size.x <= 0) return;
    if (!_seeded) _seed(size);
    final Vector2 cam = cameraPosition();
    final double zoom = cameraZoom();
    final Vector2 camDelta = _lastCam == null
        ? Vector2.zero()
        : (cam - _lastCam!) * zoom;
    _lastCam = cam.clone();
    // Ignore teleports (respawn / restart) to avoid a rain "jump".
    if (camDelta.length2 > 400 * 400) camDelta.setZero();

    final double w = size.x;
    final double h = size.y;
    for (int i = 0; i < count; i++) {
      final int d = _depth[i];
      final double fall = _depthSpeed[d] * _speedJitter[i] * dt;
      double x = _x[i] + fall * _wind - camDelta.x * _depthParallax[d];
      double y = _y[i] + fall - camDelta.y * _depthParallax[d];
      if (y > h + 30) {
        y -= h + 60;
        x = _rng.nextDouble() * (w + 40) - 20;
      } else if (y < -30) {
        y += h + 60;
      }
      if (x > w + 20) x -= w + 40;
      if (x < -20) x += w + 40;
      _x[i] = x;
      _y[i] = y;
    }
  }

  @override
  void render(Canvas canvas) {
    if (!_seeded || intensity <= 0) return;
    final int visible = (count * intensity.clamp(0.0, 1.0)).round();
    final List<int> used = <int>[0, 0, 0];
    for (int i = 0; i < visible; i++) {
      final int d = _depth[i];
      final double len = _depthLength[d];
      final Float32List buf = _lines[d];
      final int k = used[d] * 4;
      // Streak points back up-wind from the drop head.
      buf[k] = _x[i] - len * _wind;
      buf[k + 1] = _y[i] - len;
      buf[k + 2] = _x[i];
      buf[k + 3] = _y[i];
      used[d]++;
    }
    for (int d = 0; d < 3; d++) {
      if (used[d] == 0) continue;
      canvas.drawRawPoints(
        PointMode.lines,
        Float32List.sublistView(_lines[d], 0, used[d] * 4),
        _paints[d],
      );
    }
  }
}

/// World-space ripples where drops hit the ground, spawned only inside the
/// camera's view. Fixed-size pool, no allocations per frame.
class RainSplashes extends Component {
  RainSplashes({required this.visibleRect, this.perSecond = 60, int seed = 11})
    : _rng = math.Random(seed),
      super(priority: 2);

  final Rect Function() visibleRect;
  final double perSecond;
  final math.Random _rng;

  static const int _max = 56;
  static const double _life = 0.42;
  final Float32List _x = Float32List(_max);
  final Float32List _y = Float32List(_max);
  final Float32List _age = Float32List(_max)..fillRange(0, _max, _life);
  double _spawnDebt = 0;
  int _next = 0;

  final Paint _ring = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1;
  final Paint _dot = Paint();

  @override
  void update(double dt) {
    for (int i = 0; i < _max; i++) {
      if (_age[i] < _life) _age[i] += dt;
    }
    final Rect r = visibleRect();
    if (r.isEmpty) return;
    _spawnDebt += perSecond * dt;
    while (_spawnDebt >= 1) {
      _spawnDebt -= 1;
      _x[_next] = r.left + _rng.nextDouble() * r.width;
      _y[_next] = r.top + _rng.nextDouble() * r.height;
      _age[_next] = 0;
      _next = (_next + 1) % _max;
    }
  }

  @override
  void render(Canvas canvas) {
    for (int i = 0; i < _max; i++) {
      final double t = _age[i] / _life;
      if (t >= 1) continue;
      final double radius = 1.5 + 8 * t;
      final double a = (1 - t) * 0.42;
      _ring.color = Color.fromRGBO(170, 225, 255, a);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(_x[i], _y[i]),
          width: radius * 2,
          height: radius * 1.3,
        ),
        _ring,
      );
      if (t < 0.18) {
        _dot.color = Color.fromRGBO(210, 240, 255, (0.18 - t) * 3);
        canvas.drawCircle(Offset(_x[i], _y[i]), 1.2, _dot);
      }
    }
  }
}
