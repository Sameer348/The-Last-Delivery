import 'package:flutter/foundation.dart';

/// Everything the game remembers between sessions. Stored only on the
/// device (see services/storage_service.dart and PRIVACY.md).
@immutable
class PlayerProgress {
  const PlayerProgress({
    required this.hasStarted,
    required this.coins,
    required this.highestUnlockedMission,
    required this.bestScores,
    required this.missionStars,
    required this.collectedShards,
    required this.totalDeliveries,
    required this.selectedBikeId,
    required this.ownedBikeIds,
  });

  factory PlayerProgress.initial() => const PlayerProgress(
    hasStarted: false,
    coins: 0,
    highestUnlockedMission: 0,
    bestScores: <String, int>{},
    missionStars: <String, int>{},
    collectedShards: <String>{},
    totalDeliveries: 0,
    selectedBikeId: defaultBikeId,
    ownedBikeIds: <String>{defaultBikeId},
  );

  /// Parses saved JSON defensively: any missing or malformed field falls
  /// back to its initial value instead of throwing, so a corrupted (or
  /// older-version) save can never crash the app.
  factory PlayerProgress.fromJson(Map<String, dynamic> json) {
    final PlayerProgress d = PlayerProgress.initial();

    int readInt(String key, int fallback) {
      final Object? v = json[key];
      return v is int && v >= 0 ? v : fallback;
    }

    Map<String, int> readIntMap(String key, {int max = 1 << 31}) {
      final Map<String, int> out = <String, int>{};
      final Object? raw = json[key];
      if (raw is Map) {
        raw.forEach((Object? k, Object? v) {
          if (k is String && v is int && v >= 0 && v <= max) out[k] = v;
        });
      }
      return Map<String, int>.unmodifiable(out);
    }

    Set<String> readStringSet(String key) {
      final Object? raw = json[key];
      return raw is List
          ? Set<String>.unmodifiable(raw.whereType<String>())
          : const <String>{};
    }

    final Set<String> owned = <String>{
      defaultBikeId,
      ...readStringSet('ownedBikeIds'),
    };

    final Object? selected = json['selectedBikeId'];
    final String selectedId = selected is String && owned.contains(selected)
        ? selected
        : d.selectedBikeId;

    final Object? started = json['hasStarted'];

    return PlayerProgress(
      hasStarted: started is bool ? started : d.hasStarted,
      coins: readInt('coins', d.coins),
      highestUnlockedMission: readInt(
        'highestUnlockedMission',
        d.highestUnlockedMission,
      ),
      bestScores: readIntMap('bestScores'),
      missionStars: readIntMap('missionStars', max: 3),
      collectedShards: readStringSet('collectedShards'),
      totalDeliveries: readInt('totalDeliveries', d.totalDeliveries),
      selectedBikeId: selectedId,
      ownedBikeIds: Set<String>.unmodifiable(owned),
    );
  }

  static const String defaultBikeId = 'street_runner';

  final bool hasStarted;
  final int coins;

  /// Zero-based index of the furthest mission the player may start.
  final int highestUnlockedMission;

  /// Best score per mission id.
  final Map<String, int> bestScores;

  /// Best star rating (1..3) per completed mission id.
  final Map<String, int> missionStars;

  /// Hidden data shards found (one per mission at most).
  final Set<String> collectedShards;
  final int totalDeliveries;
  final String selectedBikeId;
  final Set<String> ownedBikeIds;

  int get completedMissions => missionStars.length;

  int get totalStars =>
      missionStars.values.fold<int>(0, (int a, int b) => a + b);

  PlayerProgress copyWith({
    bool? hasStarted,
    int? coins,
    int? highestUnlockedMission,
    Map<String, int>? bestScores,
    Map<String, int>? missionStars,
    Set<String>? collectedShards,
    int? totalDeliveries,
    String? selectedBikeId,
    Set<String>? ownedBikeIds,
  }) {
    return PlayerProgress(
      hasStarted: hasStarted ?? this.hasStarted,
      coins: coins ?? this.coins,
      highestUnlockedMission:
          highestUnlockedMission ?? this.highestUnlockedMission,
      bestScores: bestScores ?? this.bestScores,
      missionStars: missionStars ?? this.missionStars,
      collectedShards: collectedShards ?? this.collectedShards,
      totalDeliveries: totalDeliveries ?? this.totalDeliveries,
      selectedBikeId: selectedBikeId ?? this.selectedBikeId,
      ownedBikeIds: ownedBikeIds ?? this.ownedBikeIds,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'hasStarted': hasStarted,
    'coins': coins,
    'highestUnlockedMission': highestUnlockedMission,
    'bestScores': bestScores,
    'missionStars': missionStars,
    'collectedShards': collectedShards.toList()..sort(),
    'totalDeliveries': totalDeliveries,
    'selectedBikeId': selectedBikeId,
    'ownedBikeIds': ownedBikeIds.toList()..sort(),
  };

  @override
  bool operator ==(Object other) =>
      other is PlayerProgress &&
      other.hasStarted == hasStarted &&
      other.coins == coins &&
      other.highestUnlockedMission == highestUnlockedMission &&
      mapEquals(other.bestScores, bestScores) &&
      mapEquals(other.missionStars, missionStars) &&
      setEquals(other.collectedShards, collectedShards) &&
      other.totalDeliveries == totalDeliveries &&
      other.selectedBikeId == selectedBikeId &&
      setEquals(other.ownedBikeIds, ownedBikeIds);

  @override
  int get hashCode => Object.hash(
    hasStarted,
    coins,
    highestUnlockedMission,
    Object.hashAllUnordered(
      bestScores.entries.map(
        (MapEntry<String, int> e) => Object.hash(e.key, e.value),
      ),
    ),
    Object.hashAllUnordered(
      missionStars.entries.map(
        (MapEntry<String, int> e) => Object.hash(e.key, e.value),
      ),
    ),
    Object.hashAllUnordered(collectedShards),
    totalDeliveries,
    selectedBikeId,
    Object.hashAllUnordered(ownedBikeIds),
  );
}
