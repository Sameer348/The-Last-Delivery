import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

/// Night lighting for the world.
///
/// Each frame the layer paints a darkness wash over the visible area into
/// an offscreen layer, then *erases* light shapes out of it (BlendMode
/// `dstOut` with soft radial gradients): street lamps, headlight cones,
/// beacons... So lit areas show the scene at full brightness and the rest
/// sinks into the night.
///
/// It also owns the storm: occasional lightning flashes (double flicker)
/// followed by a delayed thunder callback.
class LightingLayer extends Component {
  LightingLayer({
    required this.visibleRect,
    required this.gather,
    this.darkness = 0.4,
    this.onLightning,
    this.onThunder,
    int seed = 5,
  }) : _rng = math.Random(seed),
       super(priority: 15) {
    _nextStrike = 9 + _rng.nextDouble() * 10;
  }

  final Rect Function() visibleRect;

  /// Called every frame to register the frame's lights.
  final void Function(LightingLayer lights) gather;

  /// Opacity of the night wash (0 = no lighting effect).
  double darkness;

  /// Scales how bright lightning gets (Reduce Motion lowers it).
  double flashScale = 1;

  VoidCallback? onLightning;
  VoidCallback? onThunder;

  final math.Random _rng;

  // Frame light lists (reused).
  final List<_Glow> _glows = <_Glow>[];
  final List<_Cone> _cones = <_Cone>[];
  int _glowCount = 0;
  int _coneCount = 0;
  Rect _view = Rect.zero;

  // Storm state.
  double _time = 0;
  double _nextStrike = 0;
  double _flash = 0;
  double? _secondFlicker;
  double? _thunderAt;

  /// Current lightning brightness 0..1 (after [flashScale]).
  double get flash => _flash * flashScale;

  static const Color _night = Color(0xFF020414);
  final Paint _wash = Paint();
  final Paint _erase = Paint()..blendMode = BlendMode.dstOut;
  final Paint _flashPaint = Paint();

  /// Soft circular light. [strength] 0..1 = how much darkness it removes.
  void glow(Vector2 at, double radius, [double strength = 1]) {
    if (!_view.inflate(radius).contains(Offset(at.x, at.y))) return;
    if (_glowCount == _glows.length) _glows.add(_Glow());
    _glows[_glowCount++]
      ..x = at.x
      ..y = at.y
      ..radius = radius
      ..strength = strength;
  }

  /// Light cone from [apex] pointing along [angle] (radians).
  void cone(
    Vector2 apex,
    double angle,
    double length,
    double spread, [
    double strength = 1,
  ]) {
    if (!_view.inflate(length).contains(Offset(apex.x, apex.y))) return;
    if (_coneCount == _cones.length) _cones.add(_Cone());
    _cones[_coneCount++]
      ..x = apex.x
      ..y = apex.y
      ..angle = angle
      ..length = length
      ..spread = spread
      ..strength = strength;
  }

  @override
  void update(double dt) {
    _time += dt;
    // Lightning: bright flash decays fast; a second, weaker flicker.
    if (_flash > 0) _flash = math.max(0, _flash - dt * 3.2);
    if (_time >= _nextStrike) {
      _flash = 1;
      _secondFlicker = _time + 0.11 + _rng.nextDouble() * 0.08;
      _thunderAt = _time + 0.7 + _rng.nextDouble() * 1.1;
      _nextStrike = _time + 16 + _rng.nextDouble() * 20;
      onLightning?.call();
    }
    if (_secondFlicker != null && _time >= _secondFlicker!) {
      _flash = math.max(_flash, 0.7);
      _secondFlicker = null;
    }
    if (_thunderAt != null && _time >= _thunderAt!) {
      _thunderAt = null;
      onThunder?.call();
    }
  }

  @override
  void render(Canvas canvas) {
    _view = visibleRect();
    if (_view.isEmpty) return;
    _glowCount = 0;
    _coneCount = 0;
    gather(this);

    final Rect r = _view.inflate(8);
    final double f = flash;
    final double alpha = darkness * (1 - 0.75 * f);
    if (alpha > 0.01) {
      canvas.saveLayer(r, Paint());
      _wash.color = _night.withValues(alpha: alpha);
      canvas.drawRect(r, _wash);
      for (int i = 0; i < _glowCount; i++) {
        final _Glow g = _glows[i];
        final Offset c = Offset(g.x, g.y);
        _erase.shader = ui.Gradient.radial(
          c,
          g.radius,
          <Color>[
            Color.fromRGBO(255, 255, 255, g.strength),
            Color.fromRGBO(255, 255, 255, g.strength * 0.45),
            const Color(0x00FFFFFF),
          ],
          const <double>[0, 0.45, 1],
        );
        canvas.drawCircle(c, g.radius, _erase);
      }
      for (int i = 0; i < _coneCount; i++) {
        final _Cone k = _cones[i];
        final Offset apex = Offset(k.x, k.y);
        final Path path = Path()
          ..moveTo(apex.dx, apex.dy)
          ..arcTo(
            Rect.fromCircle(center: apex, radius: k.length),
            k.angle - k.spread,
            k.spread * 2,
            false,
          )
          ..close();
        _erase.shader = ui.Gradient.radial(
          apex,
          k.length,
          <Color>[
            Color.fromRGBO(255, 255, 255, k.strength),
            Color.fromRGBO(255, 255, 255, k.strength * 0.5),
            const Color(0x00FFFFFF),
          ],
          const <double>[0, 0.55, 1],
        );
        canvas.drawPath(path, _erase);
      }
      canvas.restore();
    }
    if (f > 0.01) {
      _flashPaint.color = Color.fromRGBO(200, 225, 255, f * 0.22);
      canvas.drawRect(r, _flashPaint);
    }
  }
}

class _Glow {
  double x = 0, y = 0, radius = 0, strength = 1;
}

class _Cone {
  double x = 0, y = 0, angle = 0, length = 0, spread = 0, strength = 1;
}

/// Screen-space edge darkening (add to the camera viewport). Pre-built
/// shader, rebuilt only when the screen size changes.
class Vignette extends Component {
  Vignette({required this.viewSize}) : super(priority: 49);

  final Vector2 Function() viewSize;
  final Paint _paint = Paint();
  Size _built = Size.zero;

  @override
  void render(Canvas canvas) {
    final Vector2 v = viewSize();
    final Size s = Size(v.x, v.y);
    if (s.isEmpty) return;
    if (s != _built) {
      _built = s;
      _paint.shader = ui.Gradient.radial(
        s.center(Offset.zero),
        s.longestSide * 0.62,
        const <Color>[Color(0x00000000), Color(0x00000000), Color(0x8C02030C)],
        const <double>[0, 0.55, 1],
      );
    }
    canvas.drawRect(Offset.zero & s, _paint);
  }
}
