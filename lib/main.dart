import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/app.dart';
import 'app/settings_sync.dart';
import 'app/theme.dart';
import 'services/audio_backend.dart';
import 'services/audio_service.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Portrait only (also enforced in ios/Runner/Info.plist).
  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
  ]);
  SystemChrome.setSystemUIOverlayStyle(AppTheme.overlayStyle);

  // Local-only save data; never throws (falls back to in-memory).
  final StorageService storage = await StorageService.create();

  // Bundled, locally generated audio only. Started in the background so a
  // slow or failing audio session never delays (or breaks) launch.
  final AudioService audio = AudioService(FlameAudioBackend());
  // Lives as long as the app, so the listener is never removed.
  bindSettings(storage, audio);
  unawaited(audio.init().then((_) => audio.setScene(AudioScene.menu)));

  runApp(LastDeliveryApp(storage: storage, audio: audio));
}
