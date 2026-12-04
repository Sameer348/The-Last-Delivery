import 'package:flutter/foundation.dart';

import '../models/mission.dart';

/// Immutable snapshot of what the Flutter HUD shows. The game publishes a
/// new one only when something visible changes (timer is rounded to 0.1 s),
/// so HUD widgets rebuild at most ~10 times per second.
@immutable
class HudState {
  const HudState({
    required this.score,
    required this.coins,
    this.timeLeft,
    this.timeLimit,
    this.stopIndex = 0,
    this.stopCount = 0,
    this.stopLabel,
    this.stopKind,
    this.distanceMeters,
    this.integrity = 100,
  });

  /// Null in Free Ride.
  final double? timeLeft;
  final double? timeLimit;
  final int score;
  final int coins;
  final int stopIndex;
  final int stopCount;
  final String? stopLabel;
  final StopKind? stopKind;
  final int? distanceMeters;
  final int integrity;

  bool get hasMission => timeLeft != null;

  @override
  bool operator ==(Object other) =>
      other is HudState &&
      other.timeLeft == timeLeft &&
      other.timeLimit == timeLimit &&
      other.score == score &&
      other.coins == coins &&
      other.stopIndex == stopIndex &&
      other.stopCount == stopCount &&
      other.stopLabel == stopLabel &&
      other.stopKind == stopKind &&
      other.distanceMeters == distanceMeters &&
      other.integrity == integrity;

  @override
  int get hashCode => Object.hash(
    timeLeft,
    timeLimit,
    score,
    coins,
    stopIndex,
    stopCount,
    stopLabel,
    stopKind,
    distanceMeters,
    integrity,
  );
}
