import 'package:flutter/material.dart';

import '../app/app_services.dart';
import '../app/theme.dart';
import '../services/audio_service.dart';
import '../services/haptics.dart';
import 'chamfer_painter.dart';

enum NeonButtonStyle { primary, secondary, ghost }

/// Custom-drawn neon button: chamfered outline, breathing glow on the
/// primary variant, press-down scale and a light haptic tick.
class NeonButton extends StatefulWidget {
  const NeonButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.caption,
    this.style = NeonButtonStyle.secondary,
    this.accent = AppColors.cyan,
    this.height = 58,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Optional small mono-spaced caption on the right side (e.g. "MISSION 3").
  final String? caption;
  final NeonButtonStyle style;
  final Color accent;
  final double height;

  bool get enabled => onPressed != null;

  @override
  State<NeonButton> createState() => _NeonButtonState();
}

class _NeonButtonState extends State<NeonButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _syncPulse();
  }

  @override
  void didUpdateWidget(NeonButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPulse();
  }

  void _syncPulse() {
    final bool shouldPulse =
        widget.style == NeonButtonStyle.primary && widget.enabled;
    if (shouldPulse && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!shouldPulse && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _setPressed(bool value) {
    if (!widget.enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  void _handleTap() {
    if (!widget.enabled) return;
    Haptics.selection();
    AppServices.maybeOf(context)?.audio.play(Sfx.ui);
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final Color accent = widget.enabled ? widget.accent : AppColors.textFaint;
    final bool primary = widget.style == NeonButtonStyle.primary;
    final bool ghost = widget.style == NeonButtonStyle.ghost;

    final List<Color> fill = primary
        ? <Color>[
            accent.withValues(alpha: 0.32),
            AppColors.purple.withValues(alpha: 0.22),
          ]
        : ghost
        ? const <Color>[Color(0x00000000), Color(0x00000000)]
        : const <Color>[Color(0xD90E1A3E), Color(0xD9070D22)];

    final Color textColor = widget.enabled
        ? AppColors.textPrimary
        : AppColors.textFaint;

    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: _handleTap,
        child: AnimatedScale(
          scale: _pressed ? 0.965 : 1,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: AnimatedBuilder(
            animation: _pulse,
            builder: (BuildContext context, Widget? child) {
              final double t = Curves.easeInOut.transform(_pulse.value);
              final double glow = !widget.enabled
                  ? 0
                  : _pressed
                  ? 1
                  : primary
                  ? 0.55 + 0.45 * t
                  : ghost
                  ? 0
                  : 0.25;
              return CustomPaint(
                painter: ChamferPainter(
                  accent: accent,
                  fill: fill,
                  glow: glow,
                  cut: 12,
                  outlineOpacity: ghost ? 0.35 : 0.9,
                ),
                child: child,
              );
            },
            child: SizedBox(
              height: widget.height,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Row(
                  children: <Widget>[
                    if (widget.icon != null) ...<Widget>[
                      Icon(widget.icon, color: accent, size: 22),
                      const SizedBox(width: 14),
                    ],
                    Expanded(
                      child: Text(
                        widget.label.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.button.copyWith(
                          color: textColor,
                          shadows: primary && widget.enabled
                              ? AppGlow.text(accent, strength: 0.5)
                              : null,
                        ),
                      ),
                    ),
                    if (widget.caption != null)
                      Text(
                        widget.caption!,
                        style: AppText.label.copyWith(
                          color: accent.withValues(alpha: 0.8),
                        ),
                      ),
                    if (widget.caption == null && widget.enabled)
                      Icon(
                        Icons.chevron_right_rounded,
                        color: accent.withValues(alpha: 0.7),
                        size: 22,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small square icon button with the same chamfered style (back, pause...).
class NeonIconButton extends StatefulWidget {
  const NeonIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.semanticLabel,
    this.accent = AppColors.cyan,
    this.size = 46,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String semanticLabel;
  final Color accent;
  final double size;

  @override
  State<NeonIconButton> createState() => _NeonIconButtonState();
}

class _NeonIconButtonState extends State<NeonIconButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          Haptics.selection();
          AppServices.maybeOf(context)?.audio.play(Sfx.ui);
          widget.onPressed();
        },
        child: AnimatedScale(
          scale: _pressed ? 0.92 : 1,
          duration: const Duration(milliseconds: 100),
          child: CustomPaint(
            painter: ChamferPainter(
              accent: widget.accent,
              cut: 9,
              glow: _pressed ? 1 : 0.25,
            ),
            child: SizedBox.square(
              dimension: widget.size,
              child: Icon(widget.icon, color: widget.accent, size: 22),
            ),
          ),
        ),
      ),
    );
  }
}
