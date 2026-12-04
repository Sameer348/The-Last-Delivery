import 'dart:ui' as ui;

import 'package:flame/components.dart' show ParticleSystemComponent;
import 'package:flame/extensions.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_last_delivery/game/components/collectible.dart';
import 'package:the_last_delivery/game/components/destination.dart';
import 'package:the_last_delivery/game/components/traffic.dart';
import 'package:the_last_delivery/game/game_event.dart';
import 'package:the_last_delivery/game/last_delivery_game.dart';
import 'package:the_last_delivery/game/map/city_layout.dart';
import 'package:the_last_delivery/game/systems/lane_planner.dart';
import 'package:the_last_delivery/game/systems/mission_system.dart';
import 'package:the_last_delivery/models/mission.dart';
import 'package:the_last_delivery/models/mission_result.dart';

const double _dt = 1 / 60;

void _run(LastDeliveryGame game, double seconds) {
  for (int i = 0; i < (seconds / _dt).round(); i++) {
    game.update(_dt);
  }
}

/// Teleports the rider (state and component) to [p].
void _teleport(LastDeliveryGame game, Vector2 p) {
  game.player.state.position.setFrom(p);
  game.player.state.speed = 0;
  game.player.position.setFrom(p);
}

LastDeliveryGame _missionGame([int index = 0]) =>
    LastDeliveryGame(mission: MissionCatalog.all[index]);

void main() {
  group('Free Ride', () {
    testWithGame<LastDeliveryGame>(
      'player spawns at HQ and rides with joystick input',
      LastDeliveryGame.new,
      (LastDeliveryGame game) async {
        await game.ready();
        final Vector2 start = game.player.position.clone();
        expect(start, game.layout.spawnPoint);
        game.input.setJoystick(1, 0);
        _run(game, 1);
        expect(game.player.position.x, greaterThan(start.x));
        expect(game.speedKmh.value, greaterThan(0));
        final Rect view = game.camera.visibleWorldRect;
        expect(view.left, greaterThanOrEqualTo(-0.01));
        expect(view.top, greaterThanOrEqualTo(-0.01));
      },
    );

    testWithGame<LastDeliveryGame>(
      'pausing drops held input',
      LastDeliveryGame.new,
      (LastDeliveryGame game) async {
        await game.ready();
        game.input.setJoystick(0, 1);
        _run(game, 0.5);
        game.pauseEngine();
        expect(game.input.direction.length, 0);
      },
    );

    testWithGame<LastDeliveryGame>(
      'huge frame time is clamped (no tunnelling through walls)',
      LastDeliveryGame.new,
      (LastDeliveryGame game) async {
        await game.ready();
        game.input.setJoystick(1, 0);
        final double x0 = game.player.position.x;
        game.update(2);
        expect(game.player.position.x - x0, lessThan(50));
      },
    );

    testWithGame<LastDeliveryGame>(
      'coins are collected through real collision detection',
      LastDeliveryGame.new,
      (LastDeliveryGame game) async {
        await game.ready();
        final CollectibleComponent coin = game.world.children
            .whereType<CollectibleComponent>()
            .first;
        _teleport(game, coin.position);
        _run(game, 0.1);
        expect(game.freeRideCoins, 1);
        expect(game.hud.value.coins, 1);
        // Collecting is one-shot.
        _run(game, 0.5);
        expect(game.freeRideCoins, 1);
      },
    );
  });

  group('Events and effects', () {
    testWithGame<LastDeliveryGame>(
      'coin pickup emits a coin event and spawns particles',
      LastDeliveryGame.new,
      (LastDeliveryGame game) async {
        await game.ready();
        final List<GameEvent> events = <GameEvent>[];
        game.onEvent = events.add;
        final CollectibleComponent coin = game.world.children
            .whereType<CollectibleComponent>()
            .first;
        _teleport(game, coin.position);
        _run(game, 0.1);
        expect(events, contains(GameEvent.coin));
        expect(
          game.world.children.whereType<ParticleSystemComponent>(),
          isNotEmpty,
        );
        // Particles remove themselves.
        _run(game, 1.5);
        expect(
          game.world.children.whereType<ParticleSystemComponent>().where(
            (ParticleSystemComponent p) => p.position == coin.position,
          ),
          isEmpty,
        );
      },
    );

    testWithGame<LastDeliveryGame>(
      'storm: lightning then thunder, and the flash frame still renders',
      LastDeliveryGame.new,
      (LastDeliveryGame game) async {
        await game.ready();
        final List<GameEvent> events = <GameEvent>[];
        game.onEvent = events.add;
        bool renderedFlash = false;
        for (int i = 0; i < 45 * 60; i++) {
          game.update(_dt);
          if (!renderedFlash && game.lighting.flash > 0.5) {
            final ui.PictureRecorder r = ui.PictureRecorder();
            game.render(ui.Canvas(r));
            r.endRecording().dispose();
            renderedFlash = true;
          }
        }
        expect(renderedFlash, isTrue);
        final int strike = events.indexOf(GameEvent.lightning);
        expect(strike, greaterThanOrEqualTo(0));
        expect(events.indexOf(GameEvent.thunder), greaterThan(strike));
      },
    );
  });

  group('Rendering', () {
    // Paints every layer onto a real canvas: a throwing render() would
    // silently stop the world from drawing everything after it.
    for (final Mission? m in <Mission?>[null, ...MissionCatalog.all]) {
      testWithGame<LastDeliveryGame>(
        'whole world renders without errors (${m?.id ?? 'free ride'})',
        () => LastDeliveryGame(mission: m),
        (LastDeliveryGame game) async {
          await game.ready();
          _run(game, 0.5);
          final ui.PictureRecorder recorder = ui.PictureRecorder();
          game.render(ui.Canvas(recorder));
          recorder.endRecording().dispose();
          // Every component type actually reached paint, the rider last.
          expect(game.player.renderedFrames, greaterThan(0));
        },
      );
    }
  });

  group('Traffic', () {
    testWithGame<LastDeliveryGame>(
      'cars stay on roads in the correct lane for 40 seconds',
      LastDeliveryGame.new,
      (LastDeliveryGame game) async {
        await game.ready();
        final LanePlanner lanes = LanePlanner(game.layout);
        // Park the rider out of the way (a plaza tile) so cars flow freely.
        _teleport(game, game.layout.centerWorld);
        expect(game.traffic.cars, isNotEmpty);
        final Map<CarComponent, Vector2> start = <CarComponent, Vector2>{
          for (final CarComponent c in game.traffic.cars) c: c.position.clone(),
        };
        for (int i = 0; i < 40 * 60; i++) {
          game.update(_dt);
          if (i % 15 != 0) continue;
          for (final CarComponent car in game.traffic.cars) {
            final (int x, int y) = game.layout.tileOf(car.position);
            expect(
              game.layout.tileAt(x, y),
              TileType.road,
              reason: 'car left the road at ($x,$y)',
            );
            final Heading4? lane = lanes.laneDirectionAt(x, y);
            if (lane != null) {
              expect(lane, car.heading, reason: 'wrong-way car at ($x,$y)');
            }
          }
        }
        // Traffic actually flows (gridlock breaker works).
        final int moved = game.traffic.cars
            .where((CarComponent c) => c.position.distanceTo(start[c]!) > 200)
            .length;
        expect(moved, greaterThan(game.traffic.cars.length * 0.6));
      },
    );
  });

  group('Missions', () {
    testWithGame<LastDeliveryGame>(
      'controls and timer are frozen until the countdown ends',
      _missionGame,
      (LastDeliveryGame game) async {
        await game.ready();
        final MissionSystem ms = game.missionSystem!;
        game.input.setJoystick(1, 0);
        _run(game, 1);
        expect(game.player.position, game.layout.spawnPoint);
        expect(ms.timeLeft, ms.mission.timeLimit);

        game.startMission();
        _run(game, 1);
        expect(game.player.position.x, greaterThan(game.layout.spawnPoint.x));
        expect(ms.timeLeft, closeTo(ms.mission.timeLimit - 1, 0.05));
        expect(game.hud.value.distanceMeters, isNotNull);
      },
    );

    testWithGame<LastDeliveryGame>(
      'reaching every beacon completes the mission and reports once',
      () => _missionGame(1),
      (LastDeliveryGame game) async {
        await game.ready();
        final List<MissionResult> results = <MissionResult>[];
        game.onMissionEnded = results.add;
        game.startMission();
        final Mission m = game.mission!;
        for (int i = 0; i < m.stops.length; i++) {
          await game.ready();
          final DestinationComponent beacon = game.world.children
              .whereType<DestinationComponent>()
              .firstWhere((DestinationComponent d) => !d.reached);
          expect(beacon.stopIndex, i);
          expect(beacon.position, game.layout.addressPoint(m.stops[i].address));
          _teleport(game, beacon.position);
          _run(game, 0.1);
        }
        _run(game, 0.5);
        expect(results, hasLength(1));
        expect(results.single.success, isTrue);
        expect(results.single.deliveries, m.stops.length);
        expect(results.single.stars, 3);
      },
    );

    testWithGame<LastDeliveryGame>(
      'crashing into a car damages the package once per crash',
      () => _missionGame(2),
      (LastDeliveryGame game) async {
        await game.ready();
        game.startMission();
        final MissionSystem ms = game.missionSystem!;
        final CarComponent car = game.traffic.cars.first;
        _teleport(game, car.position);
        _run(game, 0.05);
        expect(ms.crashes, 1);
        expect(ms.integrity, 100 - ms.mission.damagePerCrash);
        expect(game.player.invulnerable, isTrue);
        // Still overlapping / immune: no double counting.
        _run(game, 0.3);
        expect(ms.crashes, 1);
      },
    );

    testWithGame<LastDeliveryGame>(
      'running out of time fails the mission',
      _missionGame,
      (LastDeliveryGame game) async {
        await game.ready();
        MissionResult? result;
        game.onMissionEnded = (MissionResult r) => result = r;
        game.startMission();
        _run(game, game.mission!.timeLimit + 0.5);
        expect(result, isNotNull);
        expect(result!.success, isFalse);
        expect(result!.failReason, FailReason.timeUp);
        expect(game.player.controlsEnabled, isFalse);
      },
    );

    testWithGame<LastDeliveryGame>(
      'the shard is not spawned when already collected',
      () => LastDeliveryGame(mission: MissionCatalog.all[0], spawnShard: false),
      (LastDeliveryGame game) async {
        await game.ready();
        expect(
          game.world.children.whereType<CollectibleComponent>().where(
            (CollectibleComponent c) => c.kind == CollectibleKind.shard,
          ),
          isEmpty,
        );
      },
    );
  });
}
