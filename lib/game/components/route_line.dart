import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../palette.dart';

/// GPS route drawn on the street: a marching dotted line from the rider to
/// the current destination.
class RouteLineComponent extends Component {
  RouteLineComponent() : super(priority: 4);

  List<Vector2> _points = const <Vector2>[];
  double _phase = 0;
  Color color = GamePalette.cyan;

  set points(List<Vector2> value) => _points = value;

  static const double _dash = 6;
  static const double _gap = 12;

  @override
  void update(double dt) {
    _phase = (_phase + dt * 40) % (_dash + _gap);
  }

  @override
  void render(Canvas canvas) {
    if (_points.length < 2) return;
    final Paint glow = Paint()
      ..color = color.withValues(alpha: 0.12)
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final Path path = Path()..moveTo(_points.first.x, _points.first.y);
    for (int i = 1; i < _points.length; i++) {
      path.lineTo(_points[i].x, _points[i].y);
    }
    canvas.drawPath(path, glow);

    // Dashes walked along each segment, continuing the pattern across
    // corners so the march looks continuous.
    final Paint dash = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    double offset = -_phase;
    for (int i = 1; i < _points.length; i++) {
      final Vector2 a = _points[i - 1];
      final Vector2 b = _points[i];
      final double len = a.distanceTo(b);
      if (len == 0) continue;
      final double dx = (b.x - a.x) / len;
      final double dy = (b.y - a.y) / len;
      double s = offset;
      while (s < len) {
        final double s0 = s.clamp(0, len);
        final double s1 = (s + _dash).clamp(0, len);
        if (s1 > s0) {
          canvas.drawLine(
            Offset(a.x + dx * s0, a.y + dy * s0),
            Offset(a.x + dx * s1, a.y + dy * s1),
            dash,
          );
        }
        s += _dash + _gap;
      }
      offset = s - len;
    }
  }
}
