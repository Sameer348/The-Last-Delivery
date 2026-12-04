import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme.dart';

/// Text with a neon bloom that occasionally flickers like a failing tube.
class FlickerText extends StatefulWidget {
  const FlickerText(
    this.text, {
    super.key,
    required this.style,
    this.color = AppColors.cyan,
    this.flicker = true,
    this.textAlign = TextAlign.center,
  });

  final String text;
  final TextStyle style;
  final Color color;
  final bool flicker;
  final TextAlign textAlign;

  @override
  State<FlickerText> createState() => _FlickerTextState();
}

class _FlickerTextState extends State<FlickerText>
    with SingleTickerProviderStateMixin {
  // One 6-second loop; flicker happens in two short windows inside it.
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (widget.flicker && !reduceMotion) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Brightness for loop position [t]: steady most of the time, with
  /// rapid on/off stutters around 18% and 61% of the loop.
  double _brightness(double t) {
    double stutter(double center, double width) {
      final double d = (t - center).abs();
      if (d > width) return 1;
      // Square-ish wave inside the window.
      return math.sin(d * 420) > 0 ? 1 : 0.35;
    }

    return math.min(stutter(0.18, 0.025), stutter(0.61, 0.015));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, _) {
        final double b = widget.flicker ? _brightness(_controller.value) : 1;
        return Text(
          widget.text,
          textAlign: widget.textAlign,
          style: widget.style.copyWith(
            color: Color.lerp(
              widget.color.withValues(alpha: 0.55),
              AppColors.textPrimary,
              b * 0.35,
            ),
            shadows: AppGlow.text(widget.color, strength: b),
          ),
        );
      },
    );
  }
}

/// Mono-spaced section label with a leading neon tick.
class NeonLabel extends StatelessWidget {
  const NeonLabel(this.text, {super.key, this.color = AppColors.cyan});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(width: 18, height: 2, color: color),
        const SizedBox(width: 10),
        Text(text.toUpperCase(), style: AppText.label.copyWith(color: color)),
      ],
    );
  }
}
