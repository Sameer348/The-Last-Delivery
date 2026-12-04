import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:the_last_delivery/models/player_progress.dart';
import 'package:the_last_delivery/services/storage_service.dart';

void main() {
  test('progress round-trips through JSON', () {
    final PlayerProgress p = PlayerProgress.initial().copyWith(
      hasStarted: true,
      coins: 420,
      highestUnlockedMission: 3,
      bestScores: <String, int>{'m1': 900, 'm2': 1200},
      totalDeliveries: 7,
      ownedBikeIds: <String>{PlayerProgress.defaultBikeId, 'volt'},
      selectedBikeId: 'volt',
    );
    final Object? decoded = jsonDecode(jsonEncode(p.toJson()));
    expect(PlayerProgress.fromJson(decoded! as Map<String, dynamic>), p);
  });

  test('malformed fields fall back to defaults', () {
    final PlayerProgress p = PlayerProgress.fromJson(<String, dynamic>{
      'coins': -5,
      'hasStarted': 'yes',
      'selectedBikeId': 'not_owned',
      'bestScores': <String, dynamic>{'m1': 'x', 'm2': 50},
    });
    expect(p.coins, 0);
    expect(p.hasStarted, isFalse);
    expect(p.selectedBikeId, PlayerProgress.defaultBikeId);
    expect(p.bestScores, <String, int>{'m2': 50});
  });

  test('corrupt save is discarded and new game persists', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'tld.progress.v1': '{not json',
    });
    final StorageService storage = await StorageService.create();
    expect(storage.hasSave, isFalse);

    await storage.startNewGame();
    final StorageService reloaded = await StorageService.create();
    expect(reloaded.hasSave, isTrue);
  });
}
