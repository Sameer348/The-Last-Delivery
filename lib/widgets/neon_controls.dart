import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../services/haptics.dart';
import 'chamfer_painter.dart';

/// Segmented neon slider (0..1). Drag or tap anywhere on the track.
/// [onChanged] fires continuously, [onChangeEnd] once when released.
class NeonSlider extends StatelessWidget {
  const NeonSlider({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
    this.icon,
    this.accent = AppColors.cyan,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;
  final IconData? icon;
  final Color accent;

  static const int _cells = 20;

  @override
  Widget build(BuildContext context) {
    final int percent = (value * 100).round();
    void step(double delta) {
      final double v = (value + delta).clamp(0.0, 1.0);
      onChanged(v);
      onChangeEnd?.call(v);
    }

    return Semantics(
      slider: true,
      label: label,
      value: '$percent%',
      increasedValue: '${(percent + 10).clamp(0, 100)}%',
      decreasedValue: '${(percent - 10).clamp(0, 100)}%',
      onIncrease: () => step(0.1),
      onDecrease: () => step(-0.1),
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(icon, size: 18, color: accent),
                  const SizedBox(width: 10),
                ],
                Expanded(child: Text(label, style: AppText.body)),
                Text(
                  percent == 0 ? 'OFF' : '$percent%',
                  style: AppText.label.copyWith(
                    color: percent == 0 ? AppColors.textFaint : accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints c) {
                // Snap to the 5% cells so stored values match what is shown.
                double at(Offset p) =>
                    ((p.dx / c.maxWidth).clamp(0.0, 1.0) * _cells).round() /
                    _cells;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (TapUpDetails d) {
                    final double v = at(d.localPosition);
                    Haptics.selection();
                    onChanged(v);
                    onChangeEnd?.call(v);
                  },
                  onHorizontalDragUpdate: (DragUpdateDetails d) =>
                      onChanged(at(d.localPosition)),
                  onHorizontalDragEnd: (_) => onChangeEnd?.call(value),
                  child: SizedBox(
                    height: 30,
                    child: CustomPaint(
                      painter: _SliderPainter(value, accent, _cells),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SliderPainter extends CustomPainter {
  _SliderPainter(this.value, this.accent, this.cells);

  final double value;
  final Color accent;
  final int cells;

  @override
  void paint(Canvas canvas, Size size) {
    const double gap = 3;
    final double w = (size.width - gap * (cells - 1)) / cells;
    final int lit = (value * cells).round();
    final double cy = size.height / 2;
    for (int i = 0; i < cells; i++) {
      final bool on = i < lit;
      // Cells grow taller towards the loud end, like a level meter.
      final double h = 8 + 10 * (i / (cells - 1));
      final Rect r = Rect.fromLTWH(i * (w + gap), cy - h / 2, w, h);
      if (on && i == lit - 1) {
        canvas.drawRect(
          r.inflate(2),
          Paint()
            ..color = accent.withValues(alpha: 0.5)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
      }
      canvas.drawRect(
        r,
        Paint()
          ..color = on
              ? accent.withValues(alpha: 0.45 + 0.55 * (i + 1) / cells)
              : AppColors.navyLight,
      );
    }
  }

  @override
  bool shouldRepaint(_SliderPainter old) =>
      old.value != value || old.accent != accent;
}

/// Chamfered on/off switch row.
class NeonSwitch extends StatelessWidget {
  const NeonSwitch({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.description,
    this.icon,
    this.accent = AppColors.cyan,
  });

  final String label;
  final String? description;
  final bool value;
  final ValueChanged<bool> onChanged;
  final IconData? icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      button: true,
      label: label,
      hint: description,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            Haptics.selection();
            onChanged(!value);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(icon, size: 18, color: accent),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(label, style: AppText.body),
                      if (description != null)
                        Text(
                          description!,
                          style: AppText.body.copyWith(
                            fontSize: 13,
                            color: AppColors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _SwitchTrack(on: value, accent: accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SwitchTrack extends StatelessWidget {
  const _SwitchTrack({required this.on, required this.accent});

  final bool on;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 58,
      height: 30,
      child: CustomPaint(
        painter: ChamferPainter(
          accent: on ? accent : AppColors.textFaint,
          cut: 7,
          glow: on ? 0.4 : 0,
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          alignment: on ? Alignment.centerRight : Alignment.centerLeft,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 20,
            height: 18,
            margin: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: on ? accent : AppColors.textFaint,
              boxShadow: on
                  ? <BoxShadow>[
                      BoxShadow(
                        color: accent.withValues(alpha: 0.6),
                        blurRadius: 8,
                      ),
                    ]
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Row of mutually exclusive chamfered options.
class NeonSegmented<T> extends StatelessWidget {
  const NeonSegmented({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.accent = AppColors.cyan,
  });

  final String label;
  final List<T> options;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelected;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(label, style: AppText.body),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            for (final T o in options) ...<Widget>[
              Expanded(
                child: Semantics(
                  button: true,
                  selected: o == selected,
                  label: '$label ${labelOf(o)}',
                  child: ExcludeSemantics(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (o == selected) return;
                        Haptics.selection();
                        onSelected(o);
                      },
                      child: CustomPaint(
                        painter: ChamferPainter(
                          accent: o == selected ? accent : AppColors.textFaint,
                          cut: 8,
                          glow: o == selected ? 0.35 : 0,
                        ),
                        child: SizedBox(
                          height: 42,
                          child: Center(
                            child: Text(
                              labelOf(o).toUpperCase(),
                              style: AppText.label.copyWith(
                                fontSize: 11,
                                color: o == selected
                                    ? AppColors.textPrimary
                                    : AppColors.textMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (o != options.last) const SizedBox(width: 8),
            ],
          ],
        ),
      ],
    );
  }
}
