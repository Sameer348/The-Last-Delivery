import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:the_last_delivery/app/app.dart';
import 'package:the_last_delivery/services/audio_service.dart';
import 'package:the_last_delivery/services/storage_service.dart';

Future<StorageService> _storage([Map<String, Object> values = const {}]) {
  SharedPreferences.setMockInitialValues(values);
  return StorageService.create();
}

/// Advances fake time through the splash (2.6s + 0.25s hold) and the
/// cross-fade into the main menu, one frame at a time.
Future<void> _passSplash(WidgetTester tester) async {
  for (int i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('splash leads to main menu without a save', (tester) async {
    final StorageService storage = await _storage();
    await tester.pumpWidget(
      LastDeliveryApp(storage: storage, audio: AudioService.silent()),
    );

    expect(find.text('DELIVERY'), findsOneWidget);
    await _passSplash(tester);

    expect(find.text('NEW GAME'), findsOneWidget);
    expect(find.text('CONTINUE'), findsNothing);
  });

  testWidgets('new game creates a local save and opens missions', (
    tester,
  ) async {
    final StorageService storage = await _storage();
    await tester.pumpWidget(
      LastDeliveryApp(storage: storage, audio: AudioService.silent()),
    );
    await _passSplash(tester);

    await tester.tap(find.text('NEW GAME'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(storage.hasSave, isTrue);
    expect(find.text('MISSIONS'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);
  });
}
