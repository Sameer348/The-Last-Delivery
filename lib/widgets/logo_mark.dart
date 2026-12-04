import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme.dart';

/// Game emblem: a neon bicycle wheel (cyan) carrying a parcel (purple) with
/// speed streaks. [progress] 0..1 draws the emblem in, for the splash.
class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.size = 120, this.progress = 1});

  final double size;
  final double progress;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _LogoPainter(progress.clamp(0.0, 1.0))),
    );
  }
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.shortestSide;
    final Offset c = Offset(size.width / 2, size.height / 2);
    final double r = s * 0.36;

    Paint stroke(Color color, double width, {double blur = 0}) {
      final Paint p = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round;
      if (blur > 0) p.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
      return p;
    }

    // Wheel arc sweeps in with progress.
    final double sweep = 2 * math.pi * Curves.easeOutCubic.transform(progress);
    final Rect wheel = Rect.fromCircle(center: c, radius: r);
    canvas.drawArc(
      wheel,
      -math.pi / 2,
      sweep,
      false,
      stroke(AppColors.cyan.withValues(alpha: 0.6), s * 0.07, blur: 10),
    );
    canvas.drawArc(
      wheel,
      -math.pi / 2,
      sweep,
      false,
      stroke(AppColors.cyan, s * 0.035),
    );

    // Spokes.
    final double spokeT = ((progress - 0.3) / 0.4).clamp(0.0, 1.0);
    if (spokeT > 0) {
      final Paint spoke = stroke(
        AppColors.cyan.withValues(alpha: 0.45 * spokeT),
        s * 0.012,
      );
      for (int i = 0; i < 8; i++) {
        final double a = i * math.pi / 4;
        canvas.drawLine(
          c,
          c + Offset(math.cos(a), math.sin(a)) * r * 0.92 * spokeT,
          spoke,
        );
      }
    }

    // Parcel box.
    final double boxT = ((progress - 0.5) / 0.5).clamp(0.0, 1.0);
    if (boxT > 0) {
      final double b = s * 0.3 * Curves.easeOutBack.transform(boxT);
      final Rect box = Rect.fromCenter(center: c, width: b, height: b * 0.86);
      canvas.drawRect(
        box.inflate(4),
        Paint()
          ..color = AppColors.purple.withValues(alpha: 0.55 * boxT)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
      canvas.drawRect(box, Paint()..color = const Color(0xFF1A0B33));
      canvas.drawRect(box, stroke(AppColors.purple, s * 0.022));
      // Tape stripe.
      canvas.drawLine(
        box.topCenter,
        box.bottomCenter,
        stroke(AppColors.magenta.withValues(alpha: 0.9), s * 0.018),
      );
    }

    // Speed streaks to the left.
    final double streakT = ((progress - 0.7) / 0.3).clamp(0.0, 1.0);
    if (streakT > 0) {
      for (int i = 0; i < 3; i++) {
        final double y = c.dy - s * 0.1 + i * s * 0.1;
        final double len = s * (0.18 - i * 0.03) * streakT;
        canvas.drawLine(
          Offset(c.dx - r - s * 0.06, y),
          Offset(c.dx - r - s * 0.06 - len, y),
          stroke(AppColors.cyan.withValues(alpha: 0.8), s * 0.018),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
