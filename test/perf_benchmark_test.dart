import 'dart:ui' as ui;

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_last_delivery/game/last_delivery_game.dart';
import 'package:the_last_delivery/models/mission.dart';

/// UI-thread cost of one game frame (update + recording the render) in the
/// heaviest scene: the final mission with full traffic, rain, lighting and
/// particles. This is the Dart side of the 16.7 ms (60 FPS) budget;
/// GPU rasterisation is measured separately on device.
void main() {
  testWithGame<LastDeliveryGame>(
    'busiest mission frame stays well inside the 60 FPS budget',
    () => LastDeliveryGame(mission: MissionCatalog.all.last),
    (LastDeliveryGame game) async {
      await game.ready();
      game.missionSystem!.start();
      game.input.setJoystick(1, 0);

      void frame() {
        game.update(1 / 60);
        final ui.PictureRecorder rec = ui.PictureRecorder();
        game.render(ui.Canvas(rec));
        rec.endRecording().dispose();
      }

      for (int i = 0; i < 120; i++) {
        frame(); // Warm-up (JIT, caches).
      }
      final List<int> us = <int>[];
      final Stopwatch sw = Stopwatch();
      for (int i = 0; i < 600; i++) {
        // Steer around so the camera, traffic and lights keep changing.
        game.input.setJoystick(i % 240 < 120 ? 1 : 0, i % 240 < 120 ? 0 : 1);
        sw
          ..reset()
          ..start();
        frame();
        us.add(sw.elapsedMicroseconds);
      }
      us.sort();
      final double avg = us.reduce((int a, int b) => a + b) / us.length / 1000;
      final double p95 = us[(us.length * 0.95).floor()] / 1000;
      final double worst = us.last / 1000;
      // ignore: avoid_print
      print(
        'frame cost: avg ${avg.toStringAsFixed(2)} ms, '
        'p95 ${p95.toStringAsFixed(2)} ms, max ${worst.toStringAsFixed(2)} ms',
      );
      // Generous bound: this runs in a debug JIT VM, release AOT is faster.
      expect(p95, lessThan(12));
    },
  );
}
