import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'chamfer_painter.dart';

/// Arc speedometer showing km/h. Rebuilds only when [speed] changes.
class Speedometer extends StatelessWidget {
  const Speedometer({super.key, required this.speed, this.maxSpeed = 40});

  final ValueNotifier<double> speed;
  final double maxSpeed;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ValueListenableBuilder<double>(
        valueListenable: speed,
        builder: (BuildContext context, double kmh, _) {
          return Semantics(
            label: 'Speed ${kmh.round()} kilometres per hour',
            child: SizedBox.square(
              dimension: 84,
              child: CustomPaint(
                painter: _GaugePainter((kmh / maxSpeed).clamp(0.0, 1.0)),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        kmh.round().toString().padLeft(2, '0'),
                        style: AppText.title.copyWith(
                          fontSize: 24,
                          letterSpacing: 1,
                          shadows: AppGlow.text(AppColors.cyan, strength: 0.5),
                        ),
                      ),
                      Text('KM/H', style: AppText.label.copyWith(fontSize: 9)),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter(this.value);

  final double value;

  static const double _start = math.pi * 0.75;
  static const double _sweep = math.pi * 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = (Offset.zero & size).deflate(6);
    canvas.drawCircle(
      rect.center,
      rect.width / 2 + 4,
      Paint()..color = AppColors.night.withValues(alpha: 0.6),
    );
    canvas.drawArc(
      rect,
      _start,
      _sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = AppColors.navyLight,
    );
    if (value > 0) {
      canvas.drawArc(
        rect,
        _start,
        _sweep * value,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..shader = const SweepGradient(
            startAngle: _start,
            endAngle: _start + _sweep,
            colors: <Color>[
              AppColors.cyan,
              AppColors.purple,
              AppColors.magenta,
            ],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.value != value;
}

/// Chamfered label showing the current district; cross-fades on change.
class DistrictBadge extends StatelessWidget {
  const DistrictBadge({super.key, required this.district});

  final ValueNotifier<String> district;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: district,
      builder: (BuildContext context, String name, _) {
        return CustomPaint(
          painter: const ChamferPainter(
            accent: AppColors.purple,
            cut: 8,
            glow: 0.2,
            fill: <Color>[Color(0xB30E1A3E), Color(0xB3070D22)],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: Text(
                name.toUpperCase(),
                key: ValueKey<String>(name),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.label.copyWith(
                  color: AppColors.textPrimary,
                  letterSpacing: 2,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
