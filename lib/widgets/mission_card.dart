import 'package:flutter/material.dart';

import '../app/app_services.dart';
import '../app/theme.dart';
import '../models/mission.dart';
import '../services/audio_service.dart';
import '../services/haptics.dart';
import 'chamfer_painter.dart';
import 'mission_briefing.dart';

/// Entry on the mission board. Locked missions are dimmed and inert.
class MissionCard extends StatefulWidget {
  const MissionCard({
    super.key,
    required this.mission,
    required this.locked,
    required this.stars,
    required this.bestScore,
    required this.shardFound,
    required this.onTap,
  });

  final Mission mission;
  final bool locked;
  final int stars;
  final int? bestScore;
  final bool shardFound;
  final VoidCallback onTap;

  @override
  State<MissionCard> createState() => _MissionCardState();
}

class _MissionCardState extends State<MissionCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final Mission m = widget.mission;
    final bool locked = widget.locked;
    final bool done = widget.stars > 0;
    final Color accent = locked
        ? AppColors.textFaint
        : done
        ? AppColors.purple
        : AppColors.cyan;

    return Semantics(
      button: !locked,
      enabled: !locked,
      label: locked
          ? 'Mission ${m.index + 1}, locked'
          : 'Mission ${m.index + 1}, ${m.title}, ${widget.stars} stars',
      child: GestureDetector(
        onTapDown: locked ? null : (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: locked
            ? () => Haptics.light()
            : () {
                Haptics.selection();
                AppServices.maybeOf(context)?.audio.play(Sfx.ui);
                widget.onTap();
              },
        child: AnimatedScale(
          scale: _pressed ? 0.97 : 1,
          duration: const Duration(milliseconds: 110),
          child: CustomPaint(
            painter: ChamferPainter(
              accent: accent,
              cut: 14,
              glow: locked ? 0 : (done ? 0.2 : 0.45),
              outlineOpacity: locked ? 0.4 : 0.9,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 44,
                    child: Text(
                      (m.index + 1).toString().padLeft(2, '0'),
                      style: AppText.hero.copyWith(
                        fontSize: 28,
                        letterSpacing: 0,
                        color: accent,
                        shadows: locked
                            ? null
                            : AppGlow.text(accent, strength: 0.4),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          locked ? 'LOCKED' : m.title.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.button.copyWith(
                            color: locked
                                ? AppColors.textFaint
                                : AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          locked
                              ? 'Complete mission ${m.index} to unlock'
                              : '${m.client} · ${m.stops.length} stop${m.stops.length == 1 ? '' : 's'} · ${m.timeLimit.round()}s',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.label.copyWith(letterSpacing: 1),
                        ),
                        if (!locked) ...<Widget>[
                          const SizedBox(height: 8),
                          Row(
                            children: <Widget>[
                              StarRow(stars: widget.stars, size: 16),
                              const SizedBox(width: 6),
                              if (widget.shardFound)
                                const Icon(
                                  Icons.diamond_outlined,
                                  size: 15,
                                  color: AppColors.purple,
                                ),
                              const Spacer(),
                              Text(
                                widget.bestScore == null
                                    ? '+${m.reward} ◎'
                                    : 'BEST ${widget.bestScore}',
                                style: AppText.label.copyWith(
                                  color: widget.bestScore == null
                                      ? AppColors.amber
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    locked
                        ? Icons.lock_outline_rounded
                        : Icons.chevron_right_rounded,
                    color: accent,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
