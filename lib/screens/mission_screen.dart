import 'package:flutter/material.dart';

import '../app/app_services.dart';
import '../app/routes.dart';
import '../app/theme.dart';
import '../models/mission.dart';
import '../models/player_progress.dart';
import '../models/story_log.dart';
import '../widgets/game_card.dart';
import '../widgets/mission_card.dart';
import '../widgets/neon_button.dart';
import '../widgets/screen_scaffold.dart';

/// Mission selection: the story campaign in order, plus Free Ride.
class MissionScreen extends StatelessWidget {
  const MissionScreen({super.key});

  void _play(BuildContext context, String? missionId) {
    Navigator.of(context).pushNamed(
      AppRoutes.gameplay,
      arguments: GameplayArgs(missionId: missionId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final storage = AppServices.of(context).storage;
    return ScreenScaffold(
      title: 'Missions',
      subtitle: 'Dispatch board',
      body: ValueListenableBuilder<PlayerProgress>(
        valueListenable: storage.progress,
        builder: (BuildContext context, PlayerProgress progress, _) {
          const List<Mission> missions = MissionCatalog.all;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: <Widget>[
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  StatChip(
                    icon: Icons.star_rounded,
                    value: '${progress.totalStars}/${missions.length * 3}',
                  ),
                  StatChip(
                    icon: Icons.flag_rounded,
                    value: '${progress.completedMissions}/${missions.length}',
                    accent: AppColors.purple,
                  ),
                  StatChip(
                    icon: Icons.diamond_outlined,
                    value: '${progress.collectedShards.length}',
                    accent: AppColors.magenta,
                  ),
                  StatChip(
                    icon: Icons.toll_rounded,
                    value: '${progress.coins}',
                    accent: AppColors.cyan,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              for (final Mission m in missions) ...<Widget>[
                MissionCard(
                  mission: m,
                  locked: m.index > progress.highestUnlockedMission,
                  stars: progress.missionStars[m.id] ?? 0,
                  bestScore: progress.bestScores[m.id],
                  shardFound: progress.collectedShards.contains(m.shardId),
                  onTap: () => _play(context, m.id),
                ),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 8),
              NeonButton(
                label: 'Free Ride',
                icon: Icons.explore_rounded,
                caption: 'NO TIMER',
                accent: AppColors.purple,
                onPressed: () => _play(context, null),
              ),
              const SizedBox(height: 12),
              NeonButton(
                label: 'Data archive',
                icon: Icons.diamond_outlined,
                caption:
                    '${progress.collectedShards.length}/${StoryArchive.logs.length}',
                accent: AppColors.magenta,
                style: NeonButtonStyle.ghost,
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRoutes.archive),
              ),
            ],
          );
        },
      ),
    );
  }
}
