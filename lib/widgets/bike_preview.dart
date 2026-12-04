import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/bike.dart';

/// Showroom render of a bike seen from above on a lit garage pad, drawn
/// in code. Wheels idle-spin and the frame glow breathes; a locked bike is
/// shown as a dim silhouette.
class BikePreview extends StatefulWidget {
  const BikePreview({super.key, required this.bike, this.locked = false});

  final BikeStats bike;
  final bool locked;

  @override
  State<BikePreview> createState() => _BikePreviewState();
}

class _BikePreviewState extends State<BikePreview>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  @override
  void initState() {
    super.initState();
    if (!widget.locked) _c.repeat();
  }

  @override
  void didUpdateWidget(BikePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.locked && _c.isAnimating) _c.stop();
    if (!widget.locked && !_c.isAnimating) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (BuildContext context, _) => CustomPaint(
          painter: _BikePainter(widget.bike, widget.locked, _c.value),
        ),
      ),
    );
  }
}

class _BikePainter extends CustomPainter {
  _BikePainter(this.bike, this.locked, this.t);

  final BikeStats bike;
  final bool locked;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final Color c = locked ? const Color(0xFF46557F) : bike.frameColor;
    final Offset centre = size.center(Offset.zero);
    final double breathe = 0.5 + 0.5 * math.sin(t * 2 * math.pi);

    // Pad: soft pool of light plus a ring.
    canvas.drawCircle(
      centre,
      size.shortestSide * 0.48,
      Paint()
        ..shader = ui.Gradient.radial(centre, size.shortestSide * 0.48, <Color>[
          c.withValues(alpha: locked ? 0.06 : 0.16 + 0.06 * breathe),
          c.withValues(alpha: 0),
        ]),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: centre,
        width: size.width * 0.86,
        height: size.height * 0.62,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = c.withValues(alpha: 0.25),
    );

    // Bike geometry scaled to fit, facing right.
    final double len = math.min(size.width * 0.72, size.height * 1.6);
    final double wr = len * 0.2; // wheel radius (top view = long ellipse)
    final double cy = centre.dy;
    final Offset rear = Offset(centre.dx - len / 2 + wr, cy);
    final Offset front = Offset(centre.dx + len / 2 - wr, cy);

    // Headlight beam.
    if (!locked) {
      final double reach = len * 0.5;
      canvas.drawPath(
        Path()
          ..moveTo(front.dx + wr * 0.6, cy - 2)
          ..lineTo(front.dx + wr * 0.6 + reach, cy - len * 0.22)
          ..lineTo(front.dx + wr * 0.6 + reach, cy + len * 0.22)
          ..lineTo(front.dx + wr * 0.6, cy + 2)
          ..close(),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(front.dx, cy),
            Offset(front.dx + reach, cy),
            <Color>[const Color(0x55E8F6FF), const Color(0x00E8F6FF)],
          ),
      );
    }

    // Tyres with spinning tread ticks.
    final double tyreH = len * 0.075;
    for (final Offset w in <Offset>[rear, front]) {
      final RRect tyre = RRect.fromRectAndRadius(
        Rect.fromCenter(center: w, width: wr * 2, height: tyreH),
        Radius.circular(tyreH / 2),
      );
      canvas.drawRRect(tyre, Paint()..color = const Color(0xFF05060D));
      canvas.drawRRect(
        tyre,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = c.withValues(alpha: 0.45),
      );
      final Paint tread = Paint()
        ..color = c.withValues(alpha: 0.7)
        ..strokeWidth = 1.4;
      for (int i = 0; i < 5; i++) {
        final double a = t * 2 * math.pi * 3 + i * 2 * math.pi / 5;
        if (math.sin(a) <= 0) continue;
        final double x = w.dx + math.cos(a) * wr * 0.85;
        canvas.drawLine(
          Offset(x, w.dy - tyreH / 2 + 1),
          Offset(x, w.dy + tyreH / 2 - 1),
          tread,
        );
      }
    }

    // Frame with glow.
    final Paint glow = Paint()
      ..color = c.withValues(alpha: locked ? 0 : 0.35 + 0.25 * breathe)
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    final Paint frame = Paint()
      ..color = c
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(rear, front, glow);
    canvas.drawLine(rear, front, frame);
    final double barX = front.dx - wr * 0.35;
    canvas.drawLine(
      Offset(barX, cy - len * 0.17),
      Offset(barX, cy + len * 0.17),
      frame,
    );

    // Cargo box over the rear wheel (wider = tougher bike).
    final double boxW = wr * (1.1 + bike.toughnessRating * 0.6);
    final Rect box = Rect.fromCenter(
      center: rear,
      width: boxW,
      height: len * (0.16 + bike.toughnessRating * 0.08),
    );
    canvas.drawRect(box, Paint()..color = const Color(0xFF0C1024));
    canvas.drawRect(
      box,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = c.withValues(alpha: 0.8),
    );

    // Rider seen from above: shoulders + helmet.
    final Offset rider = Offset(centre.dx + len * 0.02, cy);
    canvas.drawOval(
      Rect.fromCenter(center: rider, width: len * 0.16, height: len * 0.3),
      Paint()
        ..color = locked ? const Color(0xFF1A2245) : const Color(0xFF1E2A5A),
    );
    canvas.drawCircle(
      rider + Offset(len * 0.04, 0),
      len * 0.065,
      Paint()..color = locked ? const Color(0xFF232A55) : c,
    );

    // Tail light.
    if (!locked) {
      canvas.drawCircle(
        Offset(rear.dx - wr, cy),
        3,
        Paint()..color = const Color(0xFFFF4D6D),
      );
    }
  }

  @override
  bool shouldRepaint(_BikePainter old) =>
      old.t != t || old.locked != locked || old.bike != bike;
}
