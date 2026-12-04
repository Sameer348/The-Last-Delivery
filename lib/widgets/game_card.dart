import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'chamfer_painter.dart';

/// Chamfered translucent panel used for grouped content (missions, garage
/// items, settings sections, dialogs).
class GameCard extends StatelessWidget {
  const GameCard({
    super.key,
    required this.child,
    this.title,
    this.accent = AppColors.cyan,
    this.padding = const EdgeInsets.fromLTRB(20, 18, 20, 20),
    this.glow = 0.3,
  });

  final Widget child;
  final String? title;
  final Color accent;
  final EdgeInsets padding;
  final double glow;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: ChamferPainter(accent: accent, cut: 18, glow: glow),
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (title != null) ...<Widget>[
              Row(
                children: <Widget>[
                  Container(width: 6, height: 6, color: accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title!.toUpperCase(),
                      style: AppText.label.copyWith(color: accent),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// Small pill showing an icon + value, used for coins / stats.
class StatChip extends StatelessWidget {
  const StatChip({
    super.key,
    required this.icon,
    required this.value,
    this.accent = AppColors.amber,
  });

  final IconData icon;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: ChamferPainter(accent: accent, cut: 7, glow: 0.15),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 16, color: accent),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.label.copyWith(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  letterSpacing: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
