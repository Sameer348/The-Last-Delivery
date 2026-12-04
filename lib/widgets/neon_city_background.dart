import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../app/theme.dart';

/// Animated menu backdrop: gradient night sky, two-layer neon skyline,
/// slanted rain and slowly rising glow particles.
///
/// The skyline is painted once per size inside its own [RepaintBoundary];
/// only the rain/particle layer repaints every frame, driven by a [Ticker]
/// through a [ValueNotifier] so no widget rebuilds happen per frame.
class NeonCityBackground extends StatefulWidget {
  const NeonCityBackground({super.key, this.rainDensity = 1, this.child});

  /// Multiplier for the number of rain drops (0 disables rain).
  final double rainDensity;
  final Widget? child;

  @override
  State<NeonCityBackground> createState() => _NeonCityBackgroundState();
}

class _NeonCityBackgroundState extends State<NeonCityBackground>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _time = ValueNotifier<double>(0);
  late final Ticker _ticker;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((Duration elapsed) {
      _time.value = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect the iOS "Reduce Motion" accessibility setting.
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _ticker.stop();
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                AppColors.night,
                Color(0xFF0B1238),
                Color(0xFF1A0F3D),
                Color(0xFF07091A),
              ],
              stops: <double>[0, 0.45, 0.72, 1],
            ),
          ),
        ),
        const RepaintBoundary(child: CustomPaint(painter: _SkylinePainter())),
        RepaintBoundary(
          child: CustomPaint(
            painter: _WeatherPainter(
              time: _time,
              density: _reduceMotion ? 0.35 : widget.rainDensity,
            ),
          ),
        ),
        // Ground fog to blend the skyline into the UI.
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment(0, 0.2),
                colors: <Color>[Color(0xF2050916), Color(0x00050916)],
              ),
            ),
          ),
        ),
        if (widget.child != null) widget.child!,
      ],
    );
  }
}

/// Static skyline. Buildings are generated from a fixed seed so the city
/// looks identical every launch and on every screen.
class _SkylinePainter extends CustomPainter {
  const _SkylinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final double horizon = size.height * 0.78;

    // Horizon glow.
    canvas.drawRect(
      Rect.fromLTWH(
        0,
        horizon - size.height * 0.35,
        size.width,
        size.height * 0.45,
      ),
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(size.width * 0.5, horizon),
          size.width * 0.9,
          <Color>[
            AppColors.purple.withValues(alpha: 0.28),
            AppColors.purple.withValues(alpha: 0),
          ],
        ),
    );

    _paintLayer(
      canvas,
      size,
      horizon,
      seed: 11,
      minH: 0.12,
      maxH: 0.34,
      color: const Color(0xFF1B1747),
      windowChance: 0.08,
      signs: false,
    );
    _paintLayer(
      canvas,
      size,
      horizon + 8,
      seed: 29,
      minH: 0.08,
      maxH: 0.26,
      color: const Color(0xFF0C0F2A),
      windowChance: 0.18,
      signs: true,
    );
  }

  void _paintLayer(
    Canvas canvas,
    Size size,
    double base, {
    required int seed,
    required double minH,
    required double maxH,
    required Color color,
    required double windowChance,
    required bool signs,
  }) {
    final math.Random rng = math.Random(seed);
    final Paint body = Paint()..color = color;
    final Paint window = Paint();
    double x = -10;
    while (x < size.width + 10) {
      final double w = 26 + rng.nextDouble() * 46;
      final double h = size.height * (minH + rng.nextDouble() * (maxH - minH));
      final Rect r = Rect.fromLTWH(x, base - h, w, h + size.height);
      canvas.drawRect(r, body);

      // Lit windows on a 6px grid.
      for (double wy = r.top + 8; wy < base - 6; wy += 9) {
        for (double wx = r.left + 5; wx < r.right - 5; wx += 7) {
          if (rng.nextDouble() < windowChance) {
            final bool cyan = rng.nextBool();
            window.color = (cyan ? AppColors.cyan : AppColors.amber).withValues(
              alpha: 0.25 + rng.nextDouble() * 0.45,
            );
            canvas.drawRect(Rect.fromLTWH(wx, wy, 2.5, 3.5), window);
          }
        }
      }

      // Occasional vertical neon sign on the front layer.
      if (signs && rng.nextDouble() < 0.28 && h > 60) {
        final Color c = <Color>[
          AppColors.cyan,
          AppColors.magenta,
          AppColors.purple,
        ][rng.nextInt(3)];
        final Rect sign = Rect.fromLTWH(
          r.left + w * 0.3,
          r.top + 14,
          4,
          math.min(48, h * 0.4),
        );
        canvas.drawRect(
          sign.inflate(4),
          Paint()
            ..color = c.withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        );
        canvas.drawRect(sign, Paint()..color = c);
      }

      // Antenna lights.
      if (rng.nextDouble() < 0.2) {
        canvas.drawCircle(
          Offset(r.center.dx, r.top - 6),
          2,
          Paint()..color = AppColors.danger.withValues(alpha: 0.9),
        );
      }
      x += w + rng.nextDouble() * 6;
    }
  }

  @override
  bool shouldRepaint(_SkylinePainter oldDelegate) => false;
}

/// Rain streaks and floating particles. Positions are a pure function of
/// time and a per-drop seed, so no particle state needs to be stored or
/// updated: each frame simply evaluates where every drop is.
class _WeatherPainter extends CustomPainter {
  _WeatherPainter({required this.time, required this.density})
    : super(repaint: time);

  final ValueNotifier<double> time;
  final double density;

  static const int _maxDrops = 160;
  static const int _particles = 28;
  static const double _slant = 0.18;

  // Deterministic pseudo-random in [0, 1) for a given index and channel.
  static double _hash(int i, int channel) {
    final double v = math.sin(i * 127.1 + channel * 311.7) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final double t = time.value;

    final int drops = (_maxDrops * density).round();
    final Paint rain = Paint()
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < drops; i++) {
      final double speed = 520 + _hash(i, 1) * 420; // px / s
      final double len = 10 + _hash(i, 2) * 18;
      final double travel = size.height + len + 40;
      final double y = (_hash(i, 3) * travel + t * speed) % travel - len;
      double x = _hash(i, 0) * (size.width + 80) - y * _slant;
      x = x % (size.width + 80) - 40;
      rain.color = AppColors.cyan.withValues(alpha: 0.08 + _hash(i, 4) * 0.18);
      canvas.drawLine(Offset(x, y), Offset(x - len * _slant, y + len), rain);
    }

    final Paint glow = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    for (int i = 0; i < _particles; i++) {
      final double speed = 8 + _hash(i, 5) * 18;
      final double travel = size.height + 20;
      final double y =
          size.height - ((_hash(i, 6) * travel + t * speed) % travel);
      final double x = _hash(i, 7) * size.width + math.sin(t * 0.6 + i) * 10;
      final double r = 1 + _hash(i, 8) * 1.8;
      final double fade = (y / size.height).clamp(0.0, 1.0);
      glow.color = (i.isEven ? AppColors.cyan : AppColors.purple).withValues(
        alpha: 0.45 * fade,
      );
      canvas.drawCircle(Offset(x, y), r, glow);
    }
  }

  @override
  bool shouldRepaint(_WeatherPainter oldDelegate) =>
      oldDelegate.density != density || oldDelegate.time != time;
}
