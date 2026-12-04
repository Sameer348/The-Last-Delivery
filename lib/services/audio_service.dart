import 'dart:async';

import 'package:flutter/widgets.dart';

import 'audio_backend.dart';

/// One-shot sound effects. Every file is generated locally by
/// `tools/audio/generate_audio.py` (no third-party or downloaded audio).
enum Sfx {
  coin('sfx_coin.wav', 0.55, maxVoices: 4),
  shard('sfx_shard.wav', 0.8),
  pickup('sfx_pickup.wav', 0.7),
  deliver('sfx_deliver.wav', 0.8),
  crash('sfx_crash.wav', 0.9),
  bump('sfx_bump.wav', 0.55, maxVoices: 3),
  tick('sfx_tick.wav', 0.6),
  go('sfx_go.wav', 0.75),
  warning('sfx_warning.wav', 0.5),
  ui('sfx_ui.wav', 0.5, maxVoices: 3),
  complete('sfx_complete.wav', 0.8),
  fail('sfx_fail.wav', 0.8),
  thunder('sfx_thunder.wav', 0.7);

  const Sfx(this.file, this.volume, {this.maxVoices = 2});

  final String file;
  final double volume;
  final int maxVoices;
}

/// Looping background tracks.
enum LoopTrack {
  music('music_night_shift.wav'),
  rain('amb_rain.wav');

  const LoopTrack(this.file);
  final String file;
}

/// What is on screen, which decides the loop mix.
enum AudioScene {
  /// Menus: music forward, gentle rain.
  menu(music: 0.42, rain: 0.35),

  /// Riding: rain forward, music in the background.
  ride(music: 0.24, rain: 0.6),

  /// Results: music only, rain faint.
  results(music: 0.36, rain: 0.18);

  const AudioScene({required this.music, required this.rain});
  final double music;
  final double rain;
}

/// App-wide audio: sound effects, music and rain ambience.
///
/// * The platform work lives in an [AudioBackend] so tests (and devices
///   where audio fails to start) run silently instead of crashing.
/// * Pauses all audio when the app leaves the foreground and resumes
///   when it returns (also covers iOS interruptions such as calls, which
///   move the app to `inactive`).
/// * [sfxVolume] / [musicVolume] (0..1) follow the saved settings (see
///   `bindSettings`); nothing is persisted here.
class AudioService with WidgetsBindingObserver {
  AudioService(this._backend);

  /// Audio that never touches the platform (tests, previews).
  factory AudioService.silent() => AudioService(SilentAudioBackend());

  final AudioBackend _backend;

  final ValueNotifier<double> sfxVolume = ValueNotifier<double>(1);

  /// Music and rain ambience.
  final ValueNotifier<double> musicVolume = ValueNotifier<double>(1);

  AudioScene? _scene;
  bool _ready = false;
  bool _foreground = true;
  bool _observing = false;

  /// Minimum gap between two plays of the same effect (coin trails can
  /// trigger several pickups in one frame).
  static const Duration _minGap = Duration(milliseconds: 45);
  final Map<Sfx, DateTime> _lastPlayed = <Sfx, DateTime>{};

  AudioScene? get scene => _scene;
  bool get isReady => _ready;

  /// Configures the audio session and preloads every effect. Safe to call
  /// without awaiting; effects requested before it finishes are dropped.
  Future<void> init() async {
    if (!_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
    musicVolume.addListener(_applyMix);
    try {
      await _backend.init(Sfx.values);
      _ready = true;
      _applyMix();
    } catch (e) {
      // Never let audio take the game down: keep running silently.
      debugPrint('AudioService: audio unavailable ($e)');
    }
  }

  void play(Sfx sfx) {
    final double volume = sfxVolume.value;
    if (!_ready || !_foreground || volume <= 0) return;
    final DateTime now = DateTime.now();
    final DateTime? last = _lastPlayed[sfx];
    if (last != null && now.difference(last) < _minGap) return;
    _lastPlayed[sfx] = now;
    _backend.play(sfx, sfx.volume * volume);
  }

  /// Switches the loop mix for [scene] (cross-fades volumes).
  void setScene(AudioScene scene) {
    if (_scene == scene) return;
    _scene = scene;
    _applyMix();
  }

  void _applyMix() {
    final AudioScene? s = _scene;
    if (!_ready || s == null) return;
    if (!_foreground) return;
    // Rain is ambience, tied to the music slider as "background audio".
    final double music = s.music * musicVolume.value;
    final double rain = s.rain * musicVolume.value;
    unawaited(_backend.setLoop(LoopTrack.music, music));
    unawaited(_backend.setLoop(LoopTrack.rain, rain));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final bool foreground = state == AppLifecycleState.resumed;
    if (foreground == _foreground) return;
    _foreground = foreground;
    if (!_ready) return;
    if (foreground) {
      _applyMix();
    } else {
      unawaited(_backend.pauseLoops());
    }
  }

  @visibleForTesting
  AudioBackend get backend => _backend;

  void dispose() {
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    musicVolume.removeListener(_applyMix);
    unawaited(_backend.dispose());
    sfxVolume.dispose();
    musicVolume.dispose();
  }
}
