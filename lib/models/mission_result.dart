import 'package:flutter/foundation.dart';

enum FailReason { timeUp, packageDestroyed }

/// One row of the score breakdown shown on the results screen.
@immutable
class ScoreLine {
  const ScoreLine(this.label, this.points);

  final String label;
  final int points;
}

/// Outcome of a finished (or failed) mission run.
@immutable
class MissionResult {
  const MissionResult({
    required this.missionId,
    required this.success,
    required this.score,
    required this.stars,
    required this.timeLeft,
    required this.crashes,
    required this.integrity,
    required this.deliveries,
    required this.coinsCollected,
    required this.shardFound,
    required this.rewardCoins,
    required this.breakdown,
    this.failReason,
  });

  final String missionId;
  final bool success;
  final FailReason? failReason;
  final int score;

  /// 0 on failure, otherwise 1..3.
  final int stars;
  final double timeLeft;
  final int crashes;
  final int integrity;
  final int deliveries;
  final int coinsCollected;
  final bool shardFound;

  /// Coins banked to the wallet: mission reward (on success) + pickups.
  final int rewardCoins;
  final List<ScoreLine> breakdown;
}
