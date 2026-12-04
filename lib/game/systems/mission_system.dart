import 'dart:math' as math;

import '../../models/mission.dart';
import '../../models/mission_result.dart';

enum MissionPhase { briefing, running, completed, failed }

/// Rules, timer and scoring for one mission run. Pure Dart, no engine
/// types, so the whole rule set is unit tested directly.
///
/// Scoring:
///  * each delivery stop ........ +300
///  * each coin ................. +25
///  * hidden data shard ......... +500
///  * each crash ................ -100 (and package damage)
///  * on success only: time bonus (+20 per whole second left) and
///    integrity bonus (+3 per integrity point).
///
/// Stars (success only): 1 for finishing, +1 if at least 25% of the time
/// remains, +1 for a crash-free run.
class MissionSystem {
  MissionSystem(this.mission, {this.damageScale = 1})
    : timeLeft = mission.timeLimit;

  /// The bike's crash-damage multiplier (see `BikeStats.damageTaken`).
  final double damageScale;

  /// Package damage per crash after the bike's multiplier (at least 1).
  int get damagePerCrash =>
      math.max(1, (mission.damagePerCrash * damageScale).round());

  static const int pointsPerStop = 300;
  static const int pointsPerCoin = 25;
  static const int pointsShard = 500;
  static const int crashPenalty = 100;
  static const int pointsPerSecond = 20;
  static const int pointsPerIntegrity = 3;

  final Mission mission;

  MissionPhase phase = MissionPhase.briefing;
  double timeLeft;
  int stopIndex = 0;
  int integrity = 100;
  int crashes = 0;
  int coins = 0;
  bool shardFound = false;
  FailReason? failReason;
  MissionResult? _result;

  bool get isRunning => phase == MissionPhase.running;
  bool get isOver =>
      phase == MissionPhase.completed || phase == MissionPhase.failed;
  int get stopCount => mission.stops.length;
  MissionStop? get currentStop =>
      stopIndex < mission.stops.length ? mission.stops[stopIndex] : null;

  /// The result once the mission has ended, otherwise null.
  MissionResult? get result => _result;

  /// Score so far (without end-of-run bonuses), never negative.
  int get liveScore => math.max(
    0,
    stopIndex * pointsPerStop +
        coins * pointsPerCoin +
        (shardFound ? pointsShard : 0) -
        crashes * crashPenalty,
  );

  void start() {
    if (phase == MissionPhase.briefing) phase = MissionPhase.running;
  }

  /// Advances the timer; fails the mission when time runs out.
  void update(double dt) {
    if (!isRunning) return;
    timeLeft = math.max(0, timeLeft - dt);
    if (timeLeft <= 0) _fail(FailReason.timeUp);
  }

  /// Called when the rider reaches stop [index]. Only the current stop
  /// counts, so stops must be visited in order. Returns true if accepted.
  bool reachStop(int index) {
    if (!isRunning || index != stopIndex) return false;
    stopIndex++;
    if (stopIndex >= mission.stops.length) _complete();
    return true;
  }

  void collectCoin() {
    if (isRunning) coins++;
  }

  void collectShard() {
    if (isRunning) shardFound = true;
  }

  /// A crash with traffic: score penalty and package damage.
  void registerCrash() {
    if (!isRunning) return;
    crashes++;
    integrity = math.max(0, integrity - damagePerCrash);
    if (integrity <= 0) _fail(FailReason.packageDestroyed);
  }

  int get _stars {
    int s = 1;
    if (timeLeft >= mission.timeLimit * 0.25) s++;
    if (crashes == 0) s++;
    return s;
  }

  void _complete() {
    phase = MissionPhase.completed;
    final int timeBonus = timeLeft.floor() * pointsPerSecond;
    final int integrityBonus = integrity * pointsPerIntegrity;
    _result = _buildResult(
      success: true,
      extra: <ScoreLine>[
        ScoreLine('Time bonus (${timeLeft.floor()}s)', timeBonus),
        ScoreLine('Package integrity ($integrity%)', integrityBonus),
      ],
    );
  }

  void _fail(FailReason reason) {
    phase = MissionPhase.failed;
    failReason = reason;
    _result = _buildResult(success: false, extra: const <ScoreLine>[]);
  }

  MissionResult _buildResult({
    required bool success,
    required List<ScoreLine> extra,
  }) {
    final List<ScoreLine> lines = <ScoreLine>[
      ScoreLine(
        'Deliveries ($stopIndex/${mission.stops.length})',
        stopIndex * pointsPerStop,
      ),
      ScoreLine('Coins ($coins)', coins * pointsPerCoin),
      if (shardFound) const ScoreLine('Data shard', pointsShard),
      if (crashes > 0) ScoreLine('Crashes ($crashes)', -crashes * crashPenalty),
      ...extra,
    ];
    final int total = math.max(
      0,
      lines.fold<int>(0, (int sum, ScoreLine l) => sum + l.points),
    );
    return MissionResult(
      missionId: mission.id,
      success: success,
      failReason: failReason,
      score: total,
      stars: success ? _stars : 0,
      timeLeft: timeLeft,
      crashes: crashes,
      integrity: integrity,
      deliveries: stopIndex,
      coinsCollected: coins,
      shardFound: shardFound,
      rewardCoins: coins + (success ? mission.reward : 0),
      breakdown: List<ScoreLine>.unmodifiable(lines),
    );
  }
}
