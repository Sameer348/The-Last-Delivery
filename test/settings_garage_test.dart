import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:the_last_delivery/models/bike.dart';
import 'package:the_last_delivery/models/game_settings.dart';
import 'package:the_last_delivery/models/mission.dart';
import 'package:the_last_delivery/models/player_progress.dart';
import 'package:the_last_delivery/models/story_log.dart';
import 'package:the_last_delivery/services/storage_service.dart';

Future<StorageService> _fresh([Map<String, Object> values = const {}]) {
  SharedPreferences.setMockInitialValues(values);
  return StorageService.create();
}

/// Saves progress with [coins], [stars] spread over missions and [shards].
Future<void> _give(
  StorageService s, {
  int coins = 0,
  int stars = 0,
  int shards = 0,
}) async {
  final Map<String, int> starMap = <String, int>{};
  int left = stars;
  for (final Mission m in MissionCatalog.all) {
    if (left <= 0) break;
    final int n = left >= 3 ? 3 : left;
    starMap[m.id] = n;
    left -= n;
  }
  await s.saveProgress(
    s.progress.value.copyWith(
      hasStarted: true,
      coins: coins,
      missionStars: starMap,
      collectedShards: <String>{
        for (final Mission m in MissionCatalog.all.take(shards)) m.shardId,
      },
    ),
  );
}

void main() {
  group('GameSettings', () {
    test('round-trips through JSON', () {
      const GameSettings s = GameSettings(
        musicVolume: 0.3,
        sfxVolume: 0.7,
        haptics: false,
        reduceMotion: true,
        joystickSize: JoystickSize.large,
      );
      expect(GameSettings.fromJson(s.toJson()), s);
    });

    test('bad values fall back or clamp instead of throwing', () {
      final GameSettings s = GameSettings.fromJson(<String, dynamic>{
        'musicVolume': 7,
        'sfxVolume': 'loud',
        'haptics': 1,
        'joystickSize': 'huge',
      });
      expect(s.musicVolume, 1);
      expect(s.sfxVolume, const GameSettings().sfxVolume);
      expect(s.haptics, isTrue);
      expect(s.joystickSize, JoystickSize.medium);
    });

    test('persist across launches and survive erasing progress', () async {
      final StorageService a = await _fresh();
      await a.startNewGame();
      await a.saveSettings(const GameSettings(sfxVolume: 0.25));
      await a.eraseProgress();
      expect(a.hasSave, isFalse);

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final StorageService b = await _fresh(<String, Object>{
        for (final String k in prefs.getKeys()) k: prefs.get(k)!,
      });
      expect(b.settings.value.sfxVolume, 0.25);
      expect(b.progress.value, PlayerProgress.initial());
    });

    test('corrupt settings JSON loads defaults', () async {
      final StorageService s = await _fresh(<String, Object>{
        'tld.settings.v1': '{oops',
        'tld.progress.v1': jsonEncode(<String, dynamic>{'coins': 5}),
      });
      expect(s.settings.value, const GameSettings());
      expect(s.progress.value.coins, 5);
    });
  });

  group('Garage', () {
    test('buying deducts coins, adds and equips the bike', () async {
      final StorageService s = await _fresh();
      await _give(s, coins: 350);
      expect(
        await s.purchaseBike(BikeStats.voltCourier),
        PurchaseResult.purchased,
      );
      final PlayerProgress p = s.progress.value;
      expect(p.coins, 50);
      expect(p.ownedBikeIds, contains(BikeStats.voltCourier.id));
      expect(p.selectedBikeId, BikeStats.voltCourier.id);
      expect(
        await s.purchaseBike(BikeStats.voltCourier),
        PurchaseResult.alreadyOwned,
      );
      expect(s.progress.value.coins, 50);
    });

    test('not enough coins changes nothing', () async {
      final StorageService s = await _fresh();
      await _give(s, coins: 100);
      expect(
        await s.purchaseBike(BikeStats.voltCourier),
        PurchaseResult.notEnoughCoins,
      );
      expect(s.progress.value.coins, 100);
      expect(s.progress.value.ownedBikeIds, hasLength(1));
    });

    test('star and shard requirements gate purchases', () async {
      final StorageService s = await _fresh();
      await _give(s, coins: 5000, stars: 5, shards: 7);
      expect(await s.purchaseBike(BikeStats.ironMule), PurchaseResult.locked);
      expect(await s.purchaseBike(BikeStats.ghostLine), PurchaseResult.locked);

      await _give(s, coins: 5000, stars: 6, shards: 8);
      expect(
        await s.purchaseBike(BikeStats.ironMule),
        PurchaseResult.purchased,
      );
      // The shard reward bike is free.
      expect(
        await s.purchaseBike(BikeStats.ghostLine),
        PurchaseResult.purchased,
      );
      expect(s.progress.value.coins, 5000 - BikeStats.ironMule.price);
    });

    test('only owned bikes can be selected', () async {
      final StorageService s = await _fresh();
      expect(await s.selectBike(BikeStats.nightHawk.id), isFalse);
      expect(s.progress.value.selectedBikeId, BikeStats.streetRunner.id);
      expect(await s.selectBike(BikeStats.streetRunner.id), isTrue);
    });

    test('catalogue: unique ids, starter is free and unlocked', () {
      expect(
        BikeStats.all.map((BikeStats b) => b.id).toSet(),
        hasLength(BikeStats.all.length),
      );
      expect(BikeStats.all.first, BikeStats.streetRunner);
      expect(PlayerProgress.defaultBikeId, BikeStats.streetRunner.id);
      expect(BikeStats.streetRunner.isFree, isTrue);
      expect(
        BikeStats.streetRunner.meetsRequirements(stars: 0, shards: 0),
        isTrue,
      );
      // Requirements are reachable within the campaign.
      for (final BikeStats b in BikeStats.all) {
        expect(
          b.requiredStars,
          lessThanOrEqualTo(MissionCatalog.all.length * 3),
        );
        expect(b.requiredShards, lessThanOrEqualTo(MissionCatalog.all.length));
      }
    });
  });

  test('story archive has exactly one log per mission, in order', () {
    expect(
      StoryArchive.logs.map((StoryLog l) => l.missionId).toList(),
      MissionCatalog.all.map((Mission m) => m.id).toList(),
    );
    for (final Mission m in MissionCatalog.all) {
      expect(StoryArchive.forMission(m.id)!.shardId, m.shardId);
    }
  });
}
