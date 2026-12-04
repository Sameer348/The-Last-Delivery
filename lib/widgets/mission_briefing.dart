import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../models/mission.dart';
import 'game_card.dart';
import 'neon_button.dart';
import 'neon_text.dart';

/// Pre-mission briefing: story text, stops and conditions. Shown over the
/// live city before the countdown.
class MissionBriefing extends StatelessWidget {
  const MissionBriefing({
    super.key,
    required this.mission,
    required this.onStart,
    required this.onBack,
    this.bestStars = 0,
  });

  final Mission mission;
  final VoidCallback onStart;
  final VoidCallback onBack;
  final int bestStars;

  String get _fragility => mission.damagePerCrash >= 34
      ? 'FRAGILE'
      : mission.damagePerCrash >= 25
      ? 'DELICATE'
      : 'STURDY';

  String get _traffic => mission.trafficDensity >= 0.8
      ? 'HEAVY'
      : mission.trafficDensity >= 0.5
      ? 'BUSY'
      : 'LIGHT';

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.night.withValues(alpha: 0.72),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: GameCard(
                title:
                    'Mission ${(mission.index + 1).toString().padLeft(2, '0')} · ${mission.client}',
                glow: 0.6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    FlickerText(
                      mission.title.toUpperCase(),
                      style: AppText.hero.copyWith(fontSize: 32),
                      textAlign: TextAlign.start,
                    ),
                    if (bestStars > 0) ...<Widget>[
                      const SizedBox(height: 8),
                      StarRow(stars: bestStars, size: 18),
                    ],
                    const SizedBox(height: 14),
                    Text(
                      mission.briefing,
                      style: AppText.body.copyWith(color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 18),
                    for (int i = 0; i < mission.stops.length; i++)
                      _StopRow(index: i, stop: mission.stops[i]),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        StatChip(
                          icon: Icons.timer_outlined,
                          value: '${mission.timeLimit.round()}s',
                          accent: AppColors.cyan,
                        ),
                        StatChip(
                          icon: Icons.directions_car_outlined,
                          value: _traffic,
                          accent: AppColors.purple,
                        ),
                        StatChip(
                          icon: Icons.shield_outlined,
                          value: _fragility,
                          accent: AppColors.magenta,
                        ),
                        StatChip(
                          icon: Icons.toll_rounded,
                          value: '+${mission.reward}',
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    NeonButton(
                      label: 'Start delivery',
                      icon: Icons.play_arrow_rounded,
                      style: NeonButtonStyle.primary,
                      onPressed: onStart,
                    ),
                    const SizedBox(height: 10),
                    NeonButton(
                      label: 'Back',
                      style: NeonButtonStyle.ghost,
                      height: 48,
                      onPressed: onBack,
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

class _StopRow extends StatelessWidget {
  const _StopRow({required this.index, required this.stop});

  final int index;
  final MissionStop stop;

  @override
  Widget build(BuildContext context) {
    final bool pickup = stop.kind == StopKind.pickup;
    final Color c = pickup ? AppColors.amber : AppColors.cyan;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(border: Border.all(color: c, width: 1.4)),
            child: Text(
              '${index + 1}',
              style: AppText.label.copyWith(color: c),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            pickup ? 'PICK UP' : 'DROP',
            style: AppText.label.copyWith(color: c),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              stop.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body,
            ),
          ),
        ],
      ),
    );
  }
}

/// Row of 3 stars with [stars] filled.
class StarRow extends StatelessWidget {
  const StarRow({
    super.key,
    required this.stars,
    this.size = 22,
    this.alignment = MainAxisAlignment.start,
  });

  final int stars;
  final double size;
  final MainAxisAlignment alignment;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$stars of 3 stars',
      child: Row(
        mainAxisAlignment: alignment,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (int i = 0; i < 3; i++)
            Padding(
              padding: EdgeInsets.only(right: size * 0.15),
              child: Icon(
                i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
                size: size,
                color: i < stars ? AppColors.amber : AppColors.textFaint,
                shadows: i < stars
                    ? AppGlow.text(AppColors.amber, strength: 0.5)
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}
