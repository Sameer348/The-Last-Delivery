import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../game/hud_state.dart';
import '../models/mission.dart';
import 'chamfer_painter.dart';

/// Formats seconds as "1:05" above a minute and "9.4" below.
String formatMissionTime(double seconds) {
  final double s = seconds < 0 ? 0 : seconds;
  if (s >= 60) {
    final int whole = s.ceil();
    return '${whole ~/ 60}:${(whole % 60).toString().padLeft(2, '0')}';
  }
  return s < 10 ? s.toStringAsFixed(1) : s.ceil().toString();
}

/// Big countdown readout. Turns magenta and pulses in the last 10 seconds.
class MissionTimer extends StatelessWidget {
  const MissionTimer({
    super.key,
    required this.timeLeft,
    required this.timeLimit,
  });

  final double timeLeft;
  final double timeLimit;

  @override
  Widget build(BuildContext context) {
    final bool urgent = timeLeft <= 10;
    final Color color = urgent ? AppColors.magenta : AppColors.cyan;
    final double frac = timeLimit <= 0
        ? 0
        : (timeLeft / timeLimit).clamp(0.0, 1.0);
    // Pulse once per second while urgent (driven by the value itself, so no
    // extra animation controller is needed).
    final double pulse = urgent ? 1 + 0.08 * (timeLeft % 1) : 1;
    return Semantics(
      label: 'Time left ${timeLeft.ceil()} seconds',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Transform.scale(
            scale: pulse,
            child: Text(
              formatMissionTime(timeLeft),
              style: AppText.hero.copyWith(
                fontSize: 34,
                letterSpacing: 1,
                color: urgent ? AppColors.magenta : AppColors.textPrimary,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                shadows: AppGlow.text(color, strength: urgent ? 0.9 : 0.5),
              ),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: 96,
            height: 3,
            child: Stack(
              children: <Widget>[
                Container(color: AppColors.navyLight),
                FractionallySizedBox(
                  widthFactor: frac,
                  child: Container(color: color),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Current objective: stop name, pickup/drop icon, distance and progress.
class ObjectiveCard extends StatelessWidget {
  const ObjectiveCard({super.key, required this.hud});

  final HudState hud;

  @override
  Widget build(BuildContext context) {
    final bool pickup = hud.stopKind == StopKind.pickup;
    final Color accent = pickup ? AppColors.amber : AppColors.cyan;
    final String verb = hud.stopLabel == null
        ? 'ALL STOPS CLEARED'
        : pickup
        ? 'PICK UP AT'
        : 'DELIVER TO';
    return CustomPaint(
      painter: ChamferPainter(
        accent: accent,
        cut: 10,
        glow: 0.25,
        fill: const <Color>[Color(0xCC0E1A3E), Color(0xCC070D22)],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Row(
          children: <Widget>[
            Icon(
              pickup ? Icons.inventory_2_outlined : Icons.location_on_outlined,
              color: accent,
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    verb,
                    style: AppText.label.copyWith(color: accent, fontSize: 10),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    hud.stopLabel ?? '—',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.button.copyWith(
                      fontSize: 15,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  hud.distanceMeters == null ? '' : '${hud.distanceMeters} m',
                  style: AppText.button.copyWith(
                    fontSize: 15,
                    letterSpacing: 0.5,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                _StopDots(
                  index: hud.stopIndex,
                  count: hud.stopCount,
                  accent: accent,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StopDots extends StatelessWidget {
  const _StopDots({
    required this.index,
    required this.count,
    required this.accent,
  });

  final int index;
  final int count;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < count; i++)
          Container(
            margin: const EdgeInsets.only(left: 4),
            width: i == index ? 14 : 7,
            height: 7,
            decoration: BoxDecoration(
              color: i < index
                  ? accent
                  : i == index
                  ? accent.withValues(alpha: 0.6)
                  : AppColors.navyLight,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
      ],
    );
  }
}

/// Package integrity meter (crash damage).
class IntegrityBar extends StatelessWidget {
  const IntegrityBar({super.key, required this.integrity});

  final int integrity;

  @override
  Widget build(BuildContext context) {
    final double f = (integrity / 100).clamp(0.0, 1.0);
    final Color color = f > 0.5
        ? AppColors.cyan
        : f > 0.25
        ? AppColors.amber
        : AppColors.danger;
    return Semantics(
      label: 'Package integrity $integrity percent',
      child: Row(
        children: <Widget>[
          Icon(Icons.shield_outlined, size: 15, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Container(
              height: 6,
              decoration: BoxDecoration(
                color: AppColors.navyLight,
                borderRadius: BorderRadius.circular(2),
              ),
              alignment: Alignment.centerLeft,
              child: AnimatedFractionallySizedBox(
                duration: const Duration(milliseconds: 300),
                widthFactor: f,
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(2),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: color.withValues(alpha: 0.6),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$integrity%',
            style: AppText.label.copyWith(
              color: AppColors.textPrimary,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
