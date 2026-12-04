import 'package:flutter/material.dart';

import '../app/routes.dart';
import '../app/theme.dart';
import '../models/mission.dart';
import '../models/mission_result.dart';
import '../widgets/game_card.dart';
import '../widgets/neon_button.dart';
import '../widgets/neon_city_background.dart';
import '../widgets/neon_text.dart';
import '../widgets/result_widgets.dart';

/// Failure screen: why the run ended, what was achieved, and a tip.
class GameOverScreen extends StatelessWidget {
  const GameOverScreen({super.key, required this.args});

  final ResultArgs args;

  @override
  Widget build(BuildContext context) {
    final MissionResult r = args.result;
    final Mission? mission = MissionCatalog.byId(r.missionId);
    final bool destroyed = r.failReason == FailReason.packageDestroyed;
    final String title = destroyed ? 'PACKAGE LOST' : "TIME'S UP";
    final Color color = destroyed ? AppColors.danger : AppColors.magenta;
    final String tip = destroyed
        ? 'Cars brake for you if you stay in their lane ahead of them. '
              'Cut across junctions only when the way is clear.'
        : 'Follow the dotted GPS line: streets are faster than sidewalks, '
              'and parks slow you down. Ease off the stick before sharp turns.';

    return Scaffold(
      backgroundColor: AppColors.night,
      body: NeonCityBackground(
        rainDensity: 1.2,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 40, 22, 28),
                children: <Widget>[
                  Text(
                    'MISSION ${((mission?.index ?? 0) + 1).toString().padLeft(2, '0')} · ${mission?.title.toUpperCase() ?? ''}',
                    textAlign: TextAlign.center,
                    style: AppText.label.copyWith(color: color),
                  ),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: FlickerText(
                      title,
                      color: color,
                      style: AppText.hero.copyWith(fontSize: 44),
                    ),
                  ),
                  const SizedBox(height: 26),
                  GameCard(
                    title: 'Run report',
                    accent: color,
                    child: Column(
                      children: <Widget>[
                        StatLine(
                          label: 'Stops completed',
                          value:
                              '${r.deliveries}/${mission?.stops.length ?? 0}',
                        ),
                        StatLine(label: 'Crashes', value: '${r.crashes}'),
                        StatLine(
                          label: 'Package integrity',
                          value: '${r.integrity}%',
                        ),
                        StatLine(
                          label: 'Coins banked',
                          value: '+${r.rewardCoins}',
                        ),
                        if (r.shardFound)
                          const StatLine(label: 'Data shard', value: 'KEPT'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  GameCard(
                    title: 'Dispatcher tip',
                    accent: AppColors.purple,
                    child: Text(
                      tip,
                      style: AppText.body.copyWith(color: AppColors.textMuted),
                    ),
                  ),
                  const SizedBox(height: 26),
                  NeonButton(
                    label: 'Retry',
                    icon: Icons.replay_rounded,
                    style: NeonButtonStyle.primary,
                    accent: color,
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
