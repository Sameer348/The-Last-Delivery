import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app_services.dart';
import '../app/theme.dart';
import '../models/player_progress.dart';
import '../models/story_log.dart';
import '../widgets/game_card.dart';
import '../widgets/screen_scaffold.dart';

/// Data archive: story logs decrypted from the hidden shards. Logs not
/// yet found show as scrambled ciphertext with a hint where to look.
class ArchiveScreen extends StatelessWidget {
  const ArchiveScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final storage = AppServices.of(context).storage;
    return ScreenScaffold(
      title: 'Archive',
      subtitle: 'Data shards',
      accent: AppColors.magenta,
      body: ValueListenableBuilder<PlayerProgress>(
        valueListenable: storage.progress,
        builder: (BuildContext context, PlayerProgress p, _) {
          final int found = StoryArchive.logs
              .where((StoryLog l) => p.collectedShards.contains(l.shardId))
              .length;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: <Widget>[
              Text(
                '$found / ${StoryArchive.logs.length} DECRYPTED',
                style: AppText.label.copyWith(color: AppColors.magenta),
              ),
              const SizedBox(height: 6),
              Text(
                'One shard is hidden somewhere in every mission. They stay '
                'yours even if the delivery fails.',
                style: AppText.body.copyWith(
                  color: AppColors.textMuted,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 18),
              for (final StoryLog log in StoryArchive.logs) ...<Widget>[
                _LogCard(
                  log: log,
                  unlocked: p.collectedShards.contains(log.shardId),
                ),
                const SizedBox(height: 12),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _LogCard extends StatelessWidget {
  const _LogCard({required this.log, required this.unlocked});

  final StoryLog log;
  final bool unlocked;

  /// Deterministic "ciphertext" with the same shape as the real text.
  String get _scrambled {
    const String glyphs = r'#%&$@*+=<>/\▒░▓01';
    final math.Random rng = math.Random(log.missionId.hashCode);
    return String.fromCharCodes(
      log.text.runes.map(
        (int c) => c == 32 ? c : glyphs.codeUnitAt(rng.nextInt(glyphs.length)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int n = StoryArchive.missionNumber(log);
    return GameCard(
      title: unlocked
          ? 'Shard ${n.toString().padLeft(2, '0')} · ${log.source}'
          : 'Shard ${n.toString().padLeft(2, '0')} · Encrypted',
      accent: unlocked ? AppColors.magenta : AppColors.textFaint,
      glow: unlocked ? 0.35 : 0.1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            unlocked ? log.title.toUpperCase() : 'HIDDEN IN MISSION $n',
            style: AppText.button.copyWith(
              color: unlocked ? AppColors.textPrimary : AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          ExcludeSemantics(
            excluding: !unlocked,
            child: Text(
              unlocked ? log.text : _scrambled,
              maxLines: unlocked ? null : 2,
              overflow: unlocked ? null : TextOverflow.clip,
              style: unlocked
                  ? AppText.body.copyWith(height: 1.45)
                  : AppText.label.copyWith(
                      color: AppColors.textFaint,
                      letterSpacing: 1,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
