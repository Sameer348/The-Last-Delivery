import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:the_last_delivery/app/app.dart';
import 'package:the_last_delivery/models/bike.dart';
import 'package:the_last_delivery/models/story_log.dart';
import 'package:the_last_delivery/services/audio_service.dart';
import 'package:the_last_delivery/services/haptics.dart';
import 'package:the_last_delivery/services/storage_service.dart';

/// Pumps [n] 100 ms frames (screens have endless ambient animations, so
/// pumpAndSettle would never return).
Future<void> _frames(WidgetTester tester, [int n = 10]) async {
  for (int i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<StorageService> _openApp(WidgetTester tester, {int coins = 0}) async {
  tester.view.physicalSize = const Size(1206, 2622);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{
    'tld.progress.v1': jsonEncode(<String, dynamic>{
      'hasStarted': true,
      'coins': coins,
    }),
  });
  final StorageService storage = await StorageService.create();
  await tester.pumpWidget(
    LastDeliveryApp(storage: storage, audio: AudioService.silent()),
  );
  await _frames(tester, 40); // Splash -> menu.
  return storage;
}

void main() {
  testWidgets('garage: buy a bike through the confirm dialog', (tester) async {
    final StorageService storage = await _openApp(tester, coins: 400);
    expect(find.text('1 READY'), findsOneWidget); // Volt Courier.

    await tester.tap(find.text('GARAGE'));
    await _frames(tester);
    // Built inside the list's cache extent, so scroll it on screen.
    await tester.ensureVisible(find.text('BUY'));
    await _frames(tester, 3);
    await tester.tap(find.text('BUY'));
    await _frames(tester, 5);
    await tester.tap(find.text('BUY · 300'));
    await _frames(tester, 5);

    expect(storage.progress.value.coins, 100);
    expect(storage.progress.value.selectedBikeId, BikeStats.voltCourier.id);
  });

  testWidgets('settings: haptics switch saves and applies', (tester) async {
    final StorageService storage = await _openApp(tester);
    await tester.tap(find.text('SETTINGS'));
    await _frames(tester);

    await tester.tap(find.text('Haptics'));
    await _frames(tester, 2);
    expect(storage.settings.value.haptics, isFalse);

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('tld.settings.v1'), contains('"haptics":false'));
    Haptics.enabled = true; // Global; restore for other tests.
  });

  testWidgets('archive shows found logs and hides the rest', (tester) async {
    final StorageService storage = await _openApp(tester);
    await storage.saveProgress(
      storage.progress.value.copyWith(
        collectedShards: <String>{StoryArchive.logs.first.shardId},
      ),
    );
    await tester.tap(find.text('MISSIONS'));
    await _frames(tester);
    // Far down a lazy list: drag until it is built, then onto the screen.
    await tester.dragUntilVisible(
      find.text('DATA ARCHIVE'),
      find.byType(ListView),
      const Offset(0, -300),
    );
    await tester.ensureVisible(find.text('DATA ARCHIVE'));
    await _frames(tester, 3);
    await tester.tap(find.text('DATA ARCHIVE'));
    await _frames(tester);

    expect(find.text('1 / 8 DECRYPTED'), findsOneWidget);
    expect(find.text(StoryArchive.logs.first.text), findsOneWidget);
    expect(find.text(StoryArchive.logs[1].text), findsNothing);
    expect(find.text('HIDDEN IN MISSION 2'), findsOneWidget);
  });
}
