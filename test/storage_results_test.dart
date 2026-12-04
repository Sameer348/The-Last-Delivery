import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:the_last_delivery/models/mission_result.dart';
import 'package:the_last_delivery/models/player_progress.dart';
import 'package:the_last_delivery/services/storage_service.dart';

MissionResult _result({
  bool success = true,
  int score = 1000,
  int stars = 2,
  bool shard = false,
  int reward = 120,
}) {
  return MissionResult(
    missionId: 'm02',
    success: success,
    failReason: success ? null : FailReason.timeUp,
    score: score,
    stars: success ? stars : 0,
    timeLeft: success ? 20 : 0,
    crashes: 0,
    integrity: 100,
    deliveries: success ? 2 : 0,
    coinsCollected: 3,
    shardFound: shard,
    rewardCoins: reward,
    breakdown: const <ScoreLine>[],
  );
}

void main() {
  late StorageService storage;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    storage = await StorageService.create();
    await storage.startNewGame();
  });

  test(
    'a win saves best score, stars, coins, deliveries and unlocks next',
    () async {
      final bool best = await storage.recordMissionResult(
        _result(),
        missionIndex: 1,
        missionCount: 8,
      );
      final PlayerProgress p = storage.progress.value;
      expect(best, isTrue);
      expect(p.bestScores['m02'], 1000);
      expect(p.missionStars['m02'], 2);
      expect(p.coins, 120);
      expect(p.totalDeliveries, 2);
      expect(p.highestUnlockedMission, 2);
    },
  );

  test(
    'a worse replay keeps the best score and stars but still pays',
    () async {
      await storage.recordMissionResult(
        _result(score: 1000, stars: 3),
        missionIndex: 1,
        missionCount: 8,
      );
      final bool best = await storage.recordMissionResult(
        _result(score: 600, stars: 1, reward: 50),
        missionIndex: 1,
        missionCount: 8,
      );
      final PlayerProgress p = storage.progress.value;
      expect(best, isFalse);
      expect(p.bestScores['m02'], 1000);
      expect(p.missionStars['m02'], 3);
      expect(p.coins, 170);
    },
  );

  test('a failure unlocks nothing but keeps coins and a found shard', () async {
    await storage.recordMissionResult(
      _result(success: false, shard: true, reward: 3),
      missionIndex: 1,
      missionCount: 8,
    );
    final PlayerProgress p = storage.progress.value;
    expect(p.highestUnlockedMission, 0);
    expect(p.bestScores, isEmpty);
    expect(p.coins, 3);
    expect(p.collectedShards, contains('shard_m02'));
  });

  test('the last mission does not unlock past the catalog', () async {
    await storage.recordMissionResult(
      _result(),
      missionIndex: 7,
      missionCount: 8,
    );
    expect(storage.progress.value.highestUnlockedMission, 7);
  });

  test('results survive a restart (local device storage only)', () async {
    await storage.recordMissionResult(
      _result(),
      missionIndex: 1,
      missionCount: 8,
    );
    await storage.bankCoins(25);
    final StorageService reloaded = await StorageService.create();
    expect(reloaded.progress.value.bestScores['m02'], 1000);
    expect(reloaded.progress.value.coins, 145);
  });
}
