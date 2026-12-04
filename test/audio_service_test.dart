import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_last_delivery/services/audio_backend.dart';
import 'package:the_last_delivery/services/audio_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AudioService audio;
  late SilentAudioBackend backend;

  setUp(() async {
    backend = SilentAudioBackend();
    audio = AudioService(backend);
    await audio.init();
  });

  tearDown(() => audio.dispose());

  test('effects play once ready and are throttled per effect', () {
    audio.play(Sfx.coin);
    audio.play(Sfx.coin); // Same frame: dropped.
    audio.play(Sfx.bump); // Different effect: plays.
    expect(backend.played, <Sfx>[Sfx.coin, Sfx.bump]);
  });

  test('nothing plays before init completes', () {
    final SilentAudioBackend b = SilentAudioBackend();
    final AudioService a = AudioService(b);
    a.play(Sfx.coin);
    a.setScene(AudioScene.menu);
    expect(b.played, isEmpty);
    expect(b.loops, isEmpty);
    a.dispose();
  });

  test('sfx volume scales effects and 0 mutes them', () {
    audio.sfxVolume.value = 0.5;
    audio.play(Sfx.crash);
    expect(backend.volumes.single, closeTo(Sfx.crash.volume * 0.5, 1e-9));
    audio.sfxVolume.value = 0;
    audio.play(Sfx.bump);
    expect(backend.played, <Sfx>[Sfx.crash]);
  });

  test('scenes set the loop mix and music volume scales loops', () {
    audio.setScene(AudioScene.ride);
    expect(backend.loops[LoopTrack.rain], AudioScene.ride.rain);
    expect(backend.loops[LoopTrack.music], AudioScene.ride.music);
    audio.musicVolume.value = 0.5;
    expect(backend.loops[LoopTrack.music], AudioScene.ride.music * 0.5);
    audio.musicVolume.value = 0;
    expect(backend.loops[LoopTrack.rain], 0);
    expect(backend.loops[LoopTrack.music], 0);
  });

  test('backgrounding pauses loops and blocks effects; resume restores', () {
    audio.setScene(AudioScene.menu);
    audio.didChangeAppLifecycleState(AppLifecycleState.inactive);
    expect(backend.paused, isTrue);
    audio.play(Sfx.coin);
    expect(backend.played, isEmpty);
    audio.didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(backend.paused, isFalse);
    expect(backend.loops[LoopTrack.music], AudioScene.menu.music);
  });
}
