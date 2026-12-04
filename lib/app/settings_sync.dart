import 'package:flutter/foundation.dart';

import '../models/game_settings.dart';
import '../services/audio_service.dart';
import '../services/haptics.dart';
import '../services/storage_service.dart';

/// Applies saved settings to the services that use them (audio volumes,
/// haptics) now and whenever they change. Returns a function that stops
/// listening.
VoidCallback bindSettings(StorageService storage, AudioService audio) {
  void apply() {
    final GameSettings s = storage.settings.value;
    audio.musicVolume.value = s.musicVolume;
    audio.sfxVolume.value = s.sfxVolume;
    Haptics.enabled = s.haptics;
  }

  apply();
  storage.settings.addListener(apply);
  return () => storage.settings.removeListener(apply);
}
