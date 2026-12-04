import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:the_last_delivery/app/app.dart';
import 'package:the_last_delivery/app/routes.dart';
import 'package:the_last_delivery/services/audio_service.dart';
import 'package:the_last_delivery/services/storage_service.dart';

/// Logical portrait sizes from the smallest supported iPhone to iPad Pro.
const Map<String, Size> _devices = <String, Size>{
  'iPhone SE (2nd/3rd gen)': Size(375, 667),
  'iPhone 13 mini': Size(375, 812),
  'iPhone 17 Pro': Size(402, 874),
  'iPhone 17 Pro Max': Size(440, 956),
  'iPad mini': Size(744, 1133),
  'iPad Pro 13"': Size(1032, 1376),
};

const List<String> _routes = <String>[
  AppRoutes.home,
  AppRoutes.missions,
  AppRoutes.garage,
  AppRoutes.settings,
  AppRoutes.archive,
  AppRoutes.credits,
];

Future<void> _frames(WidgetTester tester, [int n = 10]) async {
  for (int i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  for (final MapEntry<String, Size> d in _devices.entries) {
    testWidgets('every menu screen lays out on ${d.key}', (tester) async {
      tester.view.physicalSize = d.value * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues(<String, Object>{
        // A mid-campaign save so lists, chips and captions are populated.
        'tld.progress.v1': jsonEncode(<String, dynamic>{
          'hasStarted': true,
          'coins': 123456,
          'highestUnlockedMission': 4,
          'missionStars': <String, int>{'m01_first_shift': 3},
          'bestScores': <String, int>{'m01_first_shift': 99999},
          'collectedShards': <String>['shard_m01_first_shift'],
        }),
      });
      final StorageService storage = await StorageService.create();
      await tester.pumpWidget(
        LastDeliveryApp(storage: storage, audio: AudioService.silent()),
      );
      await _frames(tester, 40);
      expect(tester.takeException(), isNull, reason: 'home');

      final NavigatorState nav = tester.state<NavigatorState>(
        find.byType(Navigator),
      );
      for (final String route in _routes.skip(1)) {
        nav.pushNamed(route);
        await _frames(tester);
        expect(tester.takeException(), isNull, reason: route);
        nav.pop();
        await _frames(tester, 5);
      }

      // Free Ride HUD, then the longest mission briefing.
      for (final String? id in <String?>[null, 'm08_the_last_delivery']) {
        nav.pushNamed(
          AppRoutes.gameplay,
          arguments: GameplayArgs(missionId: id),
        );
        await _frames(tester, 15);
        expect(tester.takeException(), isNull, reason: 'gameplay $id');
        nav.pop();
        await _frames(tester, 5);
      }
    });
  }
}
