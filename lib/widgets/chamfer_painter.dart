import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Builds a rectangle with two cut (chamfered) corners: top-left and
/// bottom-right. This shape is the visual signature of every panel and
/// button in the game.
Path chamferPath(Rect rect, double cut) {
  final double c = cut.clamp(0, rect.shortestSide / 2).toDouble();
  return Path()
    ..moveTo(rect.left + c, rect.top)
    ..lineTo(rect.right, rect.top)
    ..lineTo(rect.right, rect.bottom - c)
    ..lineTo(rect.right - c, rect.bottom)
    ..lineTo(rect.left, rect.bottom)
    ..lineTo(rect.left, rect.top + c)
    ..close();
}

/// Paints a chamfered panel: translucent gradient fill, a neon outline and an
/// optional outer glow whose intensity can be animated.
class ChamferPainter extends CustomPainter {
  const ChamferPainter({
    required this.accent,
    this.fill = const <Color>[Color(0xE60E1A3E), Color(0xE6070D22)],
    this.cut = 14,
    this.glow = 0.6,
    this.strokeWidth = 1.4,
    this.outlineOpacity = 0.9,
  });

  final Color accent;
  final List<Color> fill;
  final double cut;

  /// 0..1 strength of the outer bloom.
  final double glow;
  final double strokeWidth;
  final double outlineOpacity;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final Path path = chamferPath(rect.deflate(strokeWidth / 2), cut);

    if (glow > 0) {
      canvas.drawPath(
        path,
        Paint()
          ..color = accent.withValues(alpha: 0.45 * glow)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    }

    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(rect.topLeft, rect.bottomRight, fill),
    );

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..shader = ui.Gradient.linear(rect.topLeft, rect.bottomRight, <Color>[
          accent.withValues(alpha: outlineOpacity),
          accent.withValues(alpha: outlineOpacity * 0.35),
        ]),
    );

    // Small accent tick on the top-left chamfer for a "HUD" feel.
    final double c = cut.clamp(0, size.shortestSide / 2).toDouble();
    canvas.drawLine(
      Offset(0, c + 6),
      Offset(c + 6, 0),
      Paint()
        ..color = accent.withValues(alpha: outlineOpacity)
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(ChamferPainter oldDelegate) =>
      oldDelegate.accent != accent ||
      oldDelegate.glow != glow ||
      oldDelegate.cut != cut ||
      oldDelegate.outlineOpacity != outlineOpacity ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.fill != fill;
}
