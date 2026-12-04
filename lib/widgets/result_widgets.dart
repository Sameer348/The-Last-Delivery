import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../models/mission_result.dart';
import 'game_card.dart';

/// Three stars that pop in one after another, driven by [controller]
/// (0..1 over the results intro).
class AnimatedStars extends StatelessWidget {
  const AnimatedStars({
    super.key,
    required this.stars,
    required this.controller,
  });

  final int stars;
  final Animation<double> controller;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$stars of 3 stars',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          for (int i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: AnimatedBuilder(
                animation: controller,
                builder: (BuildContext context, _) {
                  final double start = 0.22 + i * 0.14;
                  final double t = ((controller.value - start) / 0.18).clamp(
                    0.0,
                    1.0,
                  );
                  final bool earned = i < stars;
                  final double scale = earned
                      ? Curves.elasticOut.transform(t) * 1.0
                      : 1.0;
                  return Transform.scale(
                    scale: earned ? (t == 0 ? 0.0 : scale) : 1,
                    child: Icon(
                      earned ? Icons.star_rounded : Icons.star_outline_rounded,
                      size: i == 1 ? 64 : 52,
                      color: earned ? AppColors.amber : AppColors.textFaint,
                      shadows: earned
                          ? AppGlow.text(AppColors.amber, strength: 0.8)
                          : null,
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// Score that counts up during the first half of the intro.
class CountUpScore extends StatelessWidget {
  const CountUpScore({
    super.key,
    required this.score,
    required this.controller,
  });

  final int score;
  final Animation<double> controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, _) {
        final double t = Curves.easeOutCubic.transform(
          (controller.value / 0.6).clamp(0.0, 1.0),
        );
        return Column(
          children: <Widget>[
            Text('SCORE', style: AppText.label),
            Text(
              '${(score * t).round()}',
              textAlign: TextAlign.center,
              style: AppText.hero.copyWith(
                fontSize: 40,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                shadows: AppGlow.text(AppColors.cyan, strength: 0.5),
              ),
            ),
          ],
        );
      },
    );
  }
}

class NewBestBadge extends StatelessWidget {
  const NewBestBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.magenta.withValues(alpha: 0.18),
        border: Border.all(color: AppColors.magenta),
      ),
      child: Text(
        'NEW BEST',
        style: AppText.label.copyWith(color: AppColors.magenta),
      ),
    );
  }
}

/// Itemised score lines.
class ScoreBreakdown extends StatelessWidget {
  const ScoreBreakdown({super.key, required this.result});

  final MissionResult result;

  @override
  Widget build(BuildContext context) {
    return GameCard(
      title: 'Breakdown',
      child: Column(
        children: <Widget>[
          for (final ScoreLine line in result.breakdown)
            StatLine(
              label: line.label,
              value: line.points >= 0 ? '+${line.points}' : '${line.points}',
              valueColor: line.points < 0
                  ? AppColors.danger
                  : AppColors.textPrimary,
            ),
          const Divider(color: AppColors.navyLight, height: 18),
          StatLine(
            label: 'Total',
            value: '${result.score}',
            valueColor: AppColors.cyan,
          ),
        ],
      ),
    );
  }
}

class StatLine extends StatelessWidget {
  const StatLine({
    super.key,
    required this.label,
    required this.value,
    this.valueColor = AppColors.textPrimary,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: AppText.body.copyWith(color: AppColors.textMuted),
            ),
          ),
          Text(
            value,
            style: AppText.button.copyWith(
              fontSize: 15,
              letterSpacing: 0.5,
              color: valueColor,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
