import 'package:flutter/material.dart';

import '../app/routes.dart';
import '../app/theme.dart';
import '../models/mission.dart';
import '../models/mission_result.dart';
import '../models/story_log.dart';
import '../services/haptics.dart';
import '../widgets/game_card.dart';
import '../widgets/mission_hud.dart';
import '../widgets/neon_button.dart';
import '../widgets/neon_city_background.dart';
import '../widgets/neon_text.dart';
import '../widgets/result_widgets.dart';

/// Success screen: stars pop in, score counts up, breakdown and rewards.
class MissionCompleteScreen extends StatefulWidget {
  const MissionCompleteScreen({super.key, required this.args});

  final ResultArgs args;

  @override
  State<MissionCompleteScreen> createState() => _MissionCompleteScreenState();
}

class _MissionCompleteScreenState extends State<MissionCompleteScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..forward();

  @override
  void initState() {
    super.initState();
    // A haptic tick as each earned star lands.
    for (int i = 0; i < widget.args.result.stars; i++) {
      Future<void>.delayed(Duration(milliseconds: 450 + i * 250), () {
        if (mounted) Haptics.medium();
      });
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MissionResult r = widget.args.result;
    final Mission? mission = MissionCatalog.byId(r.missionId);
    final int nextIndex = (mission?.index ?? 0) + 1;
    final Mission? next = nextIndex < MissionCatalog.all.length
        ? MissionCatalog.all[nextIndex]
        : null;
    final bool campaignDone = mission != null && next == null;
    final StoryLog? shardLog = StoryArchive.forMission(r.missionId);

    return Scaffold(
      backgroundColor: AppColors.night,
      body: NeonCityBackground(
        rainDensity: 0.5,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 28),
                children: <Widget>[
                  Text(
                    'MISSION ${((mission?.index ?? 0) + 1).toString().padLeft(2, '0')} · ${mission?.title.toUpperCase() ?? ''}',
                    textAlign: TextAlign.center,
                    style: AppText.label.copyWith(color: AppColors.purple),
                  ),
                  const SizedBox(height: 8),
                  FlickerText(
                    'DELIVERED',
                    style: AppText.hero.copyWith(fontSize: 44),
                  ),
                  const SizedBox(height: 18),
                  AnimatedStars(stars: r.stars, controller: _intro),
                  const SizedBox(height: 14),
                  CountUpScore(score: r.score, controller: _intro),
                  if (widget.args.newBest) ...<Widget>[
                    const SizedBox(height: 8),
                    const Center(child: NewBestBadge()),
                  ],
                  const SizedBox(height: 22),
                  ScoreBreakdown(result: r),
                  const SizedBox(height: 14),
                  GameCard(
                    title: 'Rewards',
                    accent: AppColors.amber,
                    child: Row(
                      children: <Widget>[
                        StatChip(
                          icon: Icons.toll_rounded,
                          value: '+${r.rewardCoins}',
                        ),
                        const SizedBox(width: 10),
                        StatChip(
                          icon: Icons.timer_outlined,
                          value: formatMissionTime(r.timeLeft),
                          accent: AppColors.cyan,
                        ),
                        if (r.shardFound) ...<Widget>[
                          const SizedBox(width: 10),
                          const StatChip(
                            icon: Icons.diamond_outlined,
                            value: 'SHARD',
                            accent: AppColors.purple,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (r.shardFound && shardLog != null) ...<Widget>[
                    const SizedBox(height: 14),
                    GameCard(
                      title: 'Shard decrypted',
                      accent: AppColors.magenta,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            shardLog.title.toUpperCase(),
                            style: AppText.button,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            shardLog.source,
                            style: AppText.body.copyWith(
                              color: AppColors.textMuted,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 12),
                          NeonButton(
                            label: 'Read in archive',
                            icon: Icons.diamond_outlined,
                            accent: AppColors.magenta,
                            style: NeonButtonStyle.ghost,
                            height: 46,
                            onPressed: () =>
                                Navigator.of(context)
                                    .pushNamed(AppRoutes.archive),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (campaignDone) ...<Widget>[
                    const SizedBox(height: 14),
                    GameCard(
                      title: 'Epilogue',
                      accent: AppColors.magenta,
                      child: Text(
                        'By sunrise the story is on every screen in Vesper '
                        "City. Helix's drones are grounded pending inquiry, and "
                        'the Last Mile Collective has more riders than ever. '
                        "Turns out the last delivery wasn't the last.",
                        style: AppText.body.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  if (next != null)
                    NeonButton(
                      label: 'Next: ${next.title}',
                      icon: Icons.arrow_forward_rounded,
                      style: NeonButtonStyle.primary,
                      onPressed: () => Navigator.of(context)
                          .pushReplacementNamed(
                            AppRoutes.gameplay,
                            arguments: GameplayArgs(missionId: next.id),
                          ),
                    ),
                  const SizedBox(height: 12),
                  NeonButton(
                    label: 'Replay',
                    icon: Icons.replay_rounded,
                    accent: AppColors.purple,
                    style: next == null
                        ? NeonButtonStyle.primary
                        : NeonButtonStyle.secondary,
                    onPressed: () => Navigator.of(context).pushReplacementNamed(
                      AppRoutes.gameplay,
                      arguments: GameplayArgs(missionId: r.missionId),
                    ),
                  ),
                  const SizedBox(height: 12),
                  NeonButton(
                    label: 'Mission board',
                    style: NeonButtonStyle.ghost,
                    height: 50,
                    onPressed: () => Navigator.of(context).pop(),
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
