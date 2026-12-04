import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/bike.dart';
import '../models/game_settings.dart';
import '../models/mission_result.dart';
import '../models/player_progress.dart';

/// Local-only persistence. On iOS SharedPreferences is backed by
/// NSUserDefaults inside the app sandbox: nothing leaves the device.
///
/// If the platform store is unavailable (e.g. in a unit test without a mock,
/// or a corrupt plist) the service keeps working in memory so the game is
/// still playable; progress just won't persist for that session.
/// Outcome of trying to buy a bike in the garage.
enum PurchaseResult { purchased, alreadyOwned, locked, notEnoughCoins }

class StorageService {
  StorageService._(
    this._prefs,
    PlayerProgress initial,
    GameSettings initialSettings,
  ) : progress = ValueNotifier<PlayerProgress>(initial),
      settings = ValueNotifier<GameSettings>(initialSettings);

  static const String _progressKey = 'tld.progress.v1';
  static const String _settingsKey = 'tld.settings.v1';

  final SharedPreferences? _prefs;

  /// Current progress. Screens listen to this to refresh automatically.
  final ValueNotifier<PlayerProgress> progress;

  /// Player preferences (audio, haptics, motion, controls).
  final ValueNotifier<GameSettings> settings;

  bool get isPersistent => _prefs != null;
  bool get hasSave => progress.value.hasStarted;

  static Future<StorageService> create() async {
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (error, stack) {
      debugPrint('StorageService: local storage unavailable: $error');
      debugPrintStack(stackTrace: stack, maxFrames: 5);
    }
    return StorageService._(
      prefs,
      _decode(prefs?.getString(_progressKey), PlayerProgress.fromJson) ??
          PlayerProgress.initial(),
      _decode(prefs?.getString(_settingsKey), GameSettings.fromJson) ??
          const GameSettings(),
    );
  }

  /// Parses a stored JSON object; null if missing or corrupt.
  static T? _decode<T>(String? raw, T Function(Map<String, dynamic>) parse) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return parse(decoded);
    } on FormatException catch (error) {
      debugPrint('StorageService: discarding corrupt save: $error');
    }
    return null;
  }

  Future<bool> _write(String key, Map<String, dynamic> json) async {
    final SharedPreferences? prefs = _prefs;
    if (prefs == null) return false;
    try {
      return await prefs.setString(key, jsonEncode(json));
    } catch (error) {
      debugPrint('StorageService: failed to save $key: $error');
      return false;
    }
  }

  /// Updates in-memory state immediately, then writes to disk. Returns
  /// `false` if the disk write failed (state is still updated in memory).
  Future<bool> saveProgress(PlayerProgress value) {
    progress.value = value;
    return _write(_progressKey, value.toJson());
  }

  /// Sets and writes settings (always writes: the notifier may already hold
  /// [value] from a live slider preview).
  Future<bool> saveSettings(GameSettings value) {
    settings.value = value;
    return _write(_settingsKey, value.toJson());
  }

  /// Wipes progress and marks a fresh campaign as started.
  Future<PlayerProgress> startNewGame() async {
    final PlayerProgress fresh = PlayerProgress.initial().copyWith(
      hasStarted: true,
    );
    await saveProgress(fresh);
    return fresh;
  }

  /// Erases campaign progress (Settings). Preferences are kept.
  Future<void> eraseProgress() => saveProgress(PlayerProgress.initial());

  /// Buys [bike] with coins if the campaign record unlocks it. Free bikes
  /// (e.g. the shard reward) are simply claimed. The new bike is equipped.
  Future<PurchaseResult> purchaseBike(BikeStats bike) async {
    final PlayerProgress p = progress.value;
    if (p.ownedBikeIds.contains(bike.id)) return PurchaseResult.alreadyOwned;
    if (!bike.meetsRequirements(
      stars: p.totalStars,
      shards: p.collectedShards.length,
    )) {
      return PurchaseResult.locked;
    }
    if (p.coins < bike.price) return PurchaseResult.notEnoughCoins;
    await saveProgress(
      p.copyWith(
        hasStarted: true,
        coins: p.coins - bike.price,
        ownedBikeIds: Set<String>.unmodifiable(<String>{
          ...p.ownedBikeIds,
          bike.id,
        }),
        selectedBikeId: bike.id,
      ),
    );
    return PurchaseResult.purchased;
  }

  /// Equips an owned bike. Returns false if it isn't owned.
  Future<bool> selectBike(String id) async {
    final PlayerProgress p = progress.value;
    if (!p.ownedBikeIds.contains(id)) return false;
    if (p.selectedBikeId != id) {
      await saveProgress(p.copyWith(selectedBikeId: id));
    }
    return true;
  }

  /// Applies a finished mission to progress and saves it.
  ///
  /// * Collected coins (and the reward, on success) go to the wallet.
  /// * On success: best score / stars are kept as the max of old and new,
  ///   the next mission unlocks and deliveries are counted.
  /// * A found data shard is kept even if the mission failed.
  ///
  /// Returns `true` if this run set a new best score.
  Future<bool> recordMissionResult(
    MissionResult result, {
    required int missionIndex,
    required int missionCount,
  }) async {
    final PlayerProgress p = progress.value;
    final int previousBest = p.bestScores[result.missionId] ?? 0;
    final bool newBest = result.success && result.score > previousBest;

    final Map<String, int> scores = Map<String, int>.of(p.bestScores);
    final Map<String, int> stars = Map<String, int>.of(p.missionStars);
    if (result.success) {
      if (newBest) scores[result.missionId] = result.score;
      final int oldStars = stars[result.missionId] ?? 0;
      if (result.stars > oldStars) stars[result.missionId] = result.stars;
    }

    final Set<String> shards = Set<String>.of(p.collectedShards);
    if (result.shardFound) shards.add('shard_${result.missionId}');

    final int unlocked = result.success
        ? math.max(
            p.highestUnlockedMission,
            math.min(missionIndex + 1, missionCount - 1),
          )
        : p.highestUnlockedMission;

    await saveProgress(
      p.copyWith(
        hasStarted: true,
        coins: p.coins + result.rewardCoins,
        bestScores: Map<String, int>.unmodifiable(scores),
        missionStars: Map<String, int>.unmodifiable(stars),
        collectedShards: Set<String>.unmodifiable(shards),
        highestUnlockedMission: unlocked,
        totalDeliveries:
            p.totalDeliveries + (result.success ? result.deliveries : 0),
      ),
    );
    return newBest;
  }

  /// Adds coins picked up outside a mission (Free Ride).
  Future<void> bankCoins(int amount) async {
    if (amount <= 0) return;
    final PlayerProgress p = progress.value;
    await saveProgress(p.copyWith(coins: p.coins + amount, hasStarted: true));
  }

  void dispose() {
    progress.dispose();
    settings.dispose();
  }
}
