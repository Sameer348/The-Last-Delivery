import 'package:flutter_test/flutter_test.dart';
import 'package:the_last_delivery/game/systems/mission_system.dart';
import 'package:the_last_delivery/models/mission.dart';
import 'package:the_last_delivery/models/mission_result.dart';

void main() {
  final Mission m = MissionCatalog.all[1]; // 2 stops, 70 s, 20 dmg

  MissionSystem started() => MissionSystem(m)..start();

  test('timer does not run during the briefing', () {
    final MissionSystem s = MissionSystem(m)..update(10);
    expect(s.timeLeft, m.timeLimit);
    expect(s.reachStop(0), isFalse);
  });

  test('stops must be reached in order', () {
    final MissionSystem s = started();
    expect(s.reachStop(1), isFalse);
    expect(s.reachStop(0), isTrue);
    expect(s.reachStop(0), isFalse);
    expect(s.stopIndex, 1);
  });

  test('perfect run: 3 stars and full bonuses', () {
    final MissionSystem s = started()
      ..update(20)
      ..collectCoin()
      ..collectCoin()
      ..collectShard()
      ..reachStop(0)
      ..reachStop(1);
    final MissionResult r = s.result!;
    expect(r.success, isTrue);
    expect(r.stars, 3);
    expect(r.deliveries, 2);
    const int expected =
        2 * MissionSystem.pointsPerStop +
        2 * MissionSystem.pointsPerCoin +
        MissionSystem.pointsShard +
        50 * MissionSystem.pointsPerSecond +
        100 * MissionSystem.pointsPerIntegrity;
    expect(r.score, expected);
    expect(r.rewardCoins, 2 + m.reward);
    expect(
      r.breakdown.fold<int>(0, (int a, ScoreLine l) => a + l.points),
      expected,
    );
  });

  test('a crash costs a star, points and integrity', () {
    final MissionSystem s = started()
      ..registerCrash()
      ..reachStop(0)
      ..reachStop(1);
    expect(s.result!.stars, 2);
    expect(s.result!.integrity, 100 - m.damagePerCrash);
    expect(
      s.result!.breakdown.any(
        (ScoreLine l) => l.points == -MissionSystem.crashPenalty,
      ),
      isTrue,
    );
  });

  test('finishing late costs the time star', () {
    final MissionSystem s = started()
      ..update(m.timeLimit * 0.8)
      ..reachStop(0)
      ..reachStop(1);
    expect(s.result!.stars, 2);
  });

  test('time running out fails the mission; coins still banked', () {
    final MissionSystem s = started()
      ..collectCoin()
      ..update(m.timeLimit + 1);
    expect(s.phase, MissionPhase.failed);
    expect(s.result!.success, isFalse);
    expect(s.result!.failReason, FailReason.timeUp);
    expect(s.result!.stars, 0);
    expect(s.result!.rewardCoins, 1);
    // Nothing changes after the end.
    s.reachStop(0);
    expect(s.stopIndex, 0);
  });

  test('enough crashes destroy the package', () {
    final MissionSystem s = started();
    final int crashesToFail = (100 / m.damagePerCrash).ceil();
    for (int i = 0; i < crashesToFail; i++) {
      s.registerCrash();
    }
    expect(s.result!.failReason, FailReason.packageDestroyed);
    expect(s.integrity, 0);
  });

  test('score never goes negative', () {
    final MissionSystem s = started()..registerCrash();
    expect(s.liveScore, 0);
  });

  test('bike damage multiplier scales crash damage (min 1)', () {
    final MissionSystem tough = MissionSystem(m, damageScale: 0.5)..start();
    tough.registerCrash();
    expect(tough.integrity, 100 - (m.damagePerCrash * 0.5).round());

    final MissionSystem fragile = MissionSystem(m, damageScale: 1.25)
      ..start()
      ..registerCrash();
    expect(fragile.integrity, 100 - (m.damagePerCrash * 1.25).round());

    expect(MissionSystem(m, damageScale: 0).damagePerCrash, 1);
  });
}
