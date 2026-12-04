import 'dart:async';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';

import 'audio_service.dart';

/// Platform side of [AudioService].
abstract interface class AudioBackend {
  Future<void> init(List<Sfx> effects);

  /// Plays [sfx] at [volume] (0..1, already mixed).
  void play(Sfx sfx, double volume);

  /// Fades [track] to [volume]; 0 pauses it, > 0 (re)starts it.
  Future<void> setLoop(LoopTrack track, double volume);
  Future<void> pauseLoops();
  Future<void> dispose();
}

/// Records calls instead of producing sound (tests, fallback).
class SilentAudioBackend implements AudioBackend {
  final List<Sfx> played = <Sfx>[];
  final List<double> volumes = <double>[];
  final Map<LoopTrack, double> loops = <LoopTrack, double>{};
  bool paused = false;

  @override
  Future<void> init(List<Sfx> effects) async {}

  @override
  void play(Sfx sfx, double volume) {
    played.add(sfx);
    volumes.add(volume);
  }

  @override
  Future<void> setLoop(LoopTrack track, double volume) async {
    loops[track] = volume;
    paused = false;
  }

  @override
  Future<void> pauseLoops() async => paused = true;

  @override
  Future<void> dispose() async {}
}

/// Real playback through flame_audio / audioplayers, from bundled assets
/// only (no URLs, no streaming, no network).
class FlameAudioBackend implements AudioBackend {
  /// iOS: AVAudioSessionCategoryAmbient — mixes with the player's own
  /// music, obeys the silent switch, never asks for the microphone.
  /// (Built directly: audioplayers' generic config cannot express
  /// "respect silence + mix", which is exactly what `ambient` means.)
  /// Android: game usage, no audio focus request (never pauses the
  /// player's music).
  static final AudioContext _context = AudioContext(
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.game,
      audioFocus: AndroidAudioFocus.none,
    ),
  );

  final Map<Sfx, AudioPool> _pools = <Sfx, AudioPool>{};
  final Map<LoopTrack, AudioPlayer> _loops = <LoopTrack, AudioPlayer>{};
  final Map<LoopTrack, double> _volume = <LoopTrack, double>{};
  final Map<LoopTrack, Timer> _fades = <LoopTrack, Timer>{};

  @override
  Future<void> init(List<Sfx> effects) async {
    FlameAudio.updatePrefix('assets/audio/');
    await AudioPlayer.global.setAudioContext(_context);
    for (final Sfx sfx in effects) {
      _pools[sfx] = await FlameAudio.createPool(
        sfx.file,
        maxPlayers: sfx.maxVoices,
        audioContext: _context,
      );
    }
  }

  @override
  void play(Sfx sfx, double volume) {
    final AudioPool? pool = _pools[sfx];
    if (pool == null) return;
    pool.start(volume: volume.clamp(0.0, 1.0)).catchError((Object e) {
      debugPrint('Audio: ${sfx.name} failed ($e)');
      return () async {};
    });
  }

  Future<AudioPlayer> _player(LoopTrack track) async {
    final AudioPlayer? existing = _loops[track];
    if (existing != null) return existing;
    final AudioPlayer p = AudioPlayer(playerId: 'loop_${track.name}')
      ..audioCache = FlameAudio.audioCache;
    _loops[track] = p;
    await p.setAudioContext(_context);
    await p.setReleaseMode(ReleaseMode.loop);
    await p.setSource(AssetSource(track.file));
    await p.setVolume(0);
    return p;
  }

  @override
  Future<void> setLoop(LoopTrack track, double target) async {
    final AudioPlayer p = await _player(track);
    _fades.remove(track)?.cancel();
    final double from = _volume[track] ?? 0;
    if (target > 0 && p.state != PlayerState.playing) await p.resume();
    // ~0.6 s linear fade in 12 steps.
    const int steps = 12;
    int i = 0;
    _fades[track] = Timer.periodic(const Duration(milliseconds: 50), (Timer t) {
      i++;
      final double v = from + (target - from) * (i / steps);
      _volume[track] = v;
      p.setVolume(v.clamp(0.0, 1.0));
      if (i >= steps) {
        t.cancel();
        _fades.remove(track);
        if (target <= 0) p.pause();
      }
    });
  }

  @override
  Future<void> pauseLoops() async {
    for (final Timer t in _fades.values) {
      t.cancel();
    }
    _fades.clear();
    for (final MapEntry<LoopTrack, AudioPlayer> e in _loops.entries) {
      _volume[e.key] = 0;
      await e.value.setVolume(0);
      await e.value.pause();
    }
  }

  @override
  Future<void> dispose() async {
    await pauseLoops();
    for (final AudioPlayer p in _loops.values) {
      await p.dispose();
    }
    for (final AudioPool pool in _pools.values) {
      await pool.dispose();
    }
  }
}
