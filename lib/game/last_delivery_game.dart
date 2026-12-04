import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;

import '../models/mission.dart';
import '../models/mission_result.dart';
import 'components/bicycle.dart';
import 'components/city_map.dart';
import 'components/collectible.dart';
import 'components/destination.dart';
import 'components/floating_text.dart';
import 'components/objective_arrow.dart';
import 'components/obstacle.dart';
import 'components/player.dart';
import 'components/route_line.dart';
import 'components/traffic.dart';
import 'components/vfx/effects.dart';
import 'components/vfx/lighting.dart';
import 'components/vfx/rain.dart';
import 'game_event.dart';
import 'hud_state.dart';
import 'input/player_input.dart';
import 'map/city_layout.dart';
import 'palette.dart';
import 'systems/collision_system.dart';
import 'systems/lane_planner.dart';
import 'systems/level_builder.dart';
import 'systems/mission_system.dart';
import 'systems/movement_system.dart';
import 'systems/route_finder.dart';

/// Flame game for The Last Delivery.
///
/// Boundary with the Flutter UI:
///  * UI -> game: [input], [startMission], [pauseEngine], [resumeEngine].
///  * game -> UI: [hud] / [speedKmh] / [district] notifiers and the
///    callbacks ([onMissionEnded], [onEvent]) used for navigation, sound
///    and haptics.
/// The game never imports widgets/screens code.
class LastDeliveryGame extends FlameGame
    with KeyboardEvents, HasCollisionDetection
    implements CollisionEvents {
  LastDeliveryGame({
    CityLayout? layout,
    this.mission,
    this.bike = BikeStats.streetRunner,
    this.spawnShard = true,
  }) : layout = layout ?? CityLayout.generate(),
       missionSystem = mission == null
           ? null
           : MissionSystem(mission, damageScale: bike.damageTaken);

  final CityLayout layout;

  /// Null in Free Ride.
  final Mission? mission;
  final MissionSystem? missionSystem;
  final BikeStats bike;

  /// False when the player already owns this mission's shard.
  final bool spawnShard;

  final PlayerInput input = PlayerInput();
  final ValueNotifier<double> speedKmh = ValueNotifier<double>(0);
  final ValueNotifier<String> district = ValueNotifier<String>('');
  late final ValueNotifier<HudState> hud = ValueNotifier<HudState>(_buildHud());

  /// Sound/haptic cues for the UI (see [GameEvent]).
  void Function(GameEvent event)? onEvent;
  void Function(MissionResult result)? onMissionEnded;

  /// Coins picked up in Free Ride (banked by the UI on exit).
  int freeRideCoins = 0;

  /// Screen-space vertical shift of the rider below screen centre (half
  /// the difference between the top HUD and bottom safe-area insets).
  double _framingOffset = 0;

  late final CityMapComponent _map;
  late final PlayerComponent player;
  late final RouteFinder _routes;
  late final RouteLineComponent _routeLine;
  late final ObjectiveArrowComponent _arrow;
  late final TrafficComponent traffic;
  DestinationComponent? _destination;

  List<Vector2> _route = const <Vector2>[];
  double _routeTimer = 0;
  bool _endReported = false;

  static const double _routeInterval = 0.3;
  static const double _metersPerTile = 6;

  double _tilesAcross = 8.5;
  static const double _lookAhead = 0.45;
  static const double _cameraStiffness = 5.5;
  static const double _maxDt = 1 / 20;
  final Vector2 _cameraTarget = Vector2.zero();

  /// Smoothed camera position before screen shake is added.
  final Vector2 _cameraBase = Vector2.zero();

  /// Screen-shake "trauma" 0..1 (offset grows with its square).
  double _trauma = 0;
  double _time = 0;
  double _sprayTimer = 0;

  late final LightingLayer lighting;
  late final List<CollectibleComponent> _collectibles;

  bool get isMission => mission != null;

  @override
  Color backgroundColor() => GamePalette.background;

  @override
  Future<void> onLoad() async {
    final Mission? m = mission;
    _routes = RouteFinder(layout);

    final LevelPlan plan = LevelBuilder(layout).build(
      seed: m?.seed ?? 99,
      coinTrails: m?.coinTrails ?? 16,
      obstacleCount: m?.obstacleCount ?? 12,
      trafficDensity: m?.trafficDensity ?? 0.5,
      reservedPoints: <Vector2>[
        if (m != null)
          for (final MissionStop s in m.stops) layout.addressPoint(s.address),
      ],
      includeShard: m != null && spawnShard,
    );

    _map = CityMapComponent(layout);
    _routeLine = RouteLineComponent();
    player =
        PlayerComponent(
            movement: MovementSystem(layout: layout),
            input: input,
            stats: bike,
            spawn: layout.spawnPoint,
            heading: layout.spawnHeading,
          )
          ..onBump = _onWallBump
          ..collisions = CollisionSystem(this)
          ..controlsEnabled = m == null;

    traffic = TrafficComponent(
      planner: LanePlanner(layout),
      spawns: plan.cars,
      rider: () => player.position,
      seed: (m?.seed ?? 99) + 1,
    );

    _collectibles = <CollectibleComponent>[
      for (final Vector2 c in plan.coins)
        CollectibleComponent(kind: CollectibleKind.coin, position: c),
      if (plan.shard != null)
        CollectibleComponent(
          kind: CollectibleKind.shard,
          position: plan.shard!,
        ),
    ];
    lighting = LightingLayer(
      visibleRect: () => camera.visibleWorldRect,
      gather: _gatherLights,
      seed: (m?.seed ?? 99) + 2,
      onLightning: () => onEvent?.call(GameEvent.lightning),
      onThunder: () => onEvent?.call(GameEvent.thunder),
    )..flashScale = reduceMotion ? 0.3 : 1;

    await world.addAll(<Component>[
      _map,
      RainSplashes(visibleRect: () => camera.visibleWorldRect),
      _routeLine,
      for (final ObstacleSpec o in plan.obstacles) ObstacleComponent(o),
      ..._collectibles,
      traffic,
      player,
      lighting,
    ]);

    _arrow = ObjectiveArrowComponent(
      target: () => _destination?.position,
      cameraCenter: () => camera.viewfinder.position,
      zoom: () => camera.viewfinder.zoom,
      distanceMeters: () => hud.value.distanceMeters ?? 0,
    );
    await camera.viewport.addAll(<Component>[
      _arrow,
      Vignette(viewSize: () => camera.viewport.size),
      RainStreaks(
        viewSize: () => camera.viewport.size,
        cameraPosition: () => _cameraBase,
        cameraZoom: () => camera.viewfinder.zoom,
      ),
    ]);

    _spawnDestination();

    camera.viewfinder.anchor = Anchor.center;
    _applyZoom(size);
    _cameraBase.setFrom(
      layout.spawnPoint - Vector2(0, _framingOffset / camera.viewfinder.zoom),
    );
    camera.viewfinder.position = _cameraBase;
    district.value = layout.districtAt(layout.spawnPoint);
    _refreshRoute();
    hud.value = _buildHud();
  }

  /// Screen-space space taken by the Flutter HUD (top) and the bottom safe
  /// area, so the off-screen objective arrow never hides under it.
  void setHudInsets({required double top, required double bottom}) {
    // Frame the rider in the middle of the unobstructed band rather than
    // the middle of the screen, so what lies ahead isn't under the HUD.
    _framingOffset = (top - bottom) / 2;
    if (!isLoaded) return;
    _arrow
      ..marginTop = top + 30
      ..marginBottom = bottom + 30;
  }

  /// Called by the UI after the briefing countdown.
  void startMission() {
    missionSystem?.start();
    player.controlsEnabled = true;
  }

  void _spawnDestination() {
    final MissionSystem? ms = missionSystem;
    final MissionStop? stop = ms?.currentStop;
    if (ms == null || stop == null) {
      _destination = null;
      return;
    }
    final DestinationComponent d = DestinationComponent(
      stopIndex: ms.stopIndex,
      stop: stop,
      position: layout.addressPoint(stop.address),
    );
    _destination = d;
    world.add(d);
    final Color c = stop.kind == StopKind.pickup
        ? GamePalette.amber
        : GamePalette.cyan;
    _routeLine.color = c;
    _arrow.color = c;
    _routeTimer = _routeInterval; // re-route immediately
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (isLoaded) _applyZoom(size);
  }

  void _applyZoom(Vector2 size) {
    if (size.x <= 0) return;
    _tilesAcross = (size.x / 46).clamp(8.0, 15.0);
    camera.viewfinder.zoom = size.x / (_tilesAcross * CityLayout.tileSize);
  }

  @override
  void update(double dt) {
    // At the root, FlameGame.update drives updateTree (lifecycle + every
    // child) and HasCollisionDetection then runs collisions, so clamping
    // here limits the step for the whole world: a hitch never makes the
    // rider or cars tunnel through walls.
    final double step = math.min(dt, _maxDt);
    super.update(step);
    missionSystem?.update(step);
    _checkMissionEnd();
    _time += step;
    _updateSpray(step);

    _routeTimer += step;
    if (_routeTimer >= _routeInterval) {
      _routeTimer = 0;
      _refreshRoute();
    }
    _updateCamera(step);
    _publishHud();
  }

  void _refreshRoute() {
    final DestinationComponent? d = _destination;
    if (d == null || d.reached) {
      _route = const <Vector2>[];
    } else {
      _route = _routes.find(player.position, d.position);
    }
    _routeLine.points = _route;
  }

  void _checkMissionEnd() {
    final MissionSystem? ms = missionSystem;
    if (ms == null || _endReported || !ms.isOver) return;
    _endReported = true;
    player.controlsEnabled = false;
    input.reset();
    _route = const <Vector2>[];
    _routeLine.points = _route;
    final MissionResult? r = ms.result;
    if (r != null) onMissionEnded?.call(r);
  }

  void _updateCamera(double dt) {
    _cameraTarget
      ..setFrom(player.state.direction)
      ..scale(player.speed * _lookAhead)
      ..add(player.position);
    _cameraTarget.y -= _framingOffset / camera.viewfinder.zoom;
    final Vector2 cam = _cameraBase;
    final double k = 1 - math.exp(-_cameraStiffness * dt);
    final Vector2 next = cam + (_cameraTarget - cam) * k;
    final double zoom = camera.viewfinder.zoom;
    final double halfW = size.x / zoom / 2;
    final double halfH = size.y / zoom / 2;
    final Vector2 world = layout.worldSize;
    next.x = halfW * 2 >= world.x
        ? world.x / 2
        : next.x.clamp(halfW, world.x - halfW);
    next.y = halfH * 2 >= world.y
        ? world.y / 2
        : next.y.clamp(halfH, world.y - halfH);
    _cameraBase.setFrom(next);
    // Screen shake on top of the smoothed position (never fed back into
    // the smoothing, so the camera doesn't drift).
    if (_trauma > 0) {
      final double mag = _trauma * _trauma * 11 / zoom;
      next.add(
        Vector2(
          math.sin(_time * 61.3) + math.sin(_time * 23.7) * 0.5,
          math.cos(_time * 57.1) + math.cos(_time * 19.9) * 0.5,
        )..scale(mag),
      );
      _trauma = math.max(0, _trauma - dt * 1.9);
    }
    camera.viewfinder.position = next;
    _map.visibleRect = camera.visibleWorldRect;
  }

  HudState _buildHud() {
    final MissionSystem? ms = missionSystem;
    int? meters;
    if (_route.length >= 2) {
      meters =
          (RouteFinder.lengthOf(_route) / CityLayout.tileSize * _metersPerTile)
              .round();
      meters = (meters / 5).round() * 5; // steadier readout
    }
    if (ms == null) {
      return HudState(
        score: freeRideCoins * MissionSystem.pointsPerCoin,
        coins: freeRideCoins,
      );
    }
    final MissionStop? stop = ms.currentStop;
    return HudState(
      timeLeft: (ms.timeLeft * 10).ceil() / 10,
      timeLimit: ms.mission.timeLimit,
      score: ms.liveScore,
      coins: ms.coins,
      stopIndex: ms.stopIndex,
      stopCount: ms.stopCount,
      stopLabel: stop?.label,
      stopKind: stop?.kind,
      distanceMeters: stop == null ? null : meters,
      integrity: ms.integrity,
    );
  }

  void _publishHud() {
    final double kmh = BikeStats.toKmh(player.speed);
    if ((kmh - speedKmh.value).abs() >= 0.5 ||
        (kmh == 0 && speedKmh.value != 0)) {
      speedKmh.value = kmh;
    }
    final String d = layout.districtAt(player.position);
    if (d != district.value) district.value = d;
    final HudState next = _buildHud();
    if (next != hud.value) hud.value = next;
  }

  void _popup(String text, Vector2 at, Color color) {
    world.add(
      FloatingTextComponent(
        text: text,
        position: at.clone()..y -= 26,
        color: color,
      ),
    );
  }

  // ---- CollisionEvents -------------------------------------------------

  @override
  void onCarCrash(CarComponent car, Vector2 at) {
    final MissionSystem? ms = missionSystem;
    if (ms != null && !ms.isRunning) return;
    ms?.registerCrash();
    _popup(
      ms == null
          ? 'CRASH'
          : '-${MissionSystem.crashPenalty}  -${ms.mission.damagePerCrash}%',
      at,
      GamePalette.red,
    );
    world
      ..add(Vfx.sparks(at: at, color: GamePalette.amber, count: 16, speed: 240))
      ..add(Vfx.debris(at: at, color: car.body));
    shake(0.75);
    onEvent?.call(GameEvent.crash);
  }

  @override
  void onObstacleBump(ObstacleComponent obstacle) {
    world.add(
      Vfx.sparks(
        at: (player.position + obstacle.position) / 2,
        color: GamePalette.amber,
        count: 6,
        speed: 110,
        length: 4,
      ),
    );
    shake(0.25);
    onEvent?.call(GameEvent.bump);
  }

  void _onWallBump(double impact) {
    final bool hard = impact > 160;
    if (hard) shake(0.3);
    onEvent?.call(hard ? GameEvent.hardBump : GameEvent.bump);
  }

  /// Adds screen-shake trauma (0..1, accumulates up to 1).
  void shake(double amount) {
    if (reduceMotion) return;
    _trauma = math.min(1, _trauma + amount);
  }

  /// Accessibility: disables screen shake (set from Settings).
  bool reduceMotion = false;

  /// Wheel spray on wet streets at speed.
  void _updateSpray(double dt) {
    if (player.speed < bike.maxSpeed * 0.45) return;
    _sprayTimer += dt;
    if (_sprayTimer < 0.07) return;
    _sprayTimer = 0;
    final Vector2 dir = player.state.direction;
    world.add(
      Vfx.spray(
        at: player.position - dir * 15,
        velocity: dir * (-player.speed * 0.3),
      ),
    );
  }

  /// Registers this frame's lights with the lighting layer.
  void _gatherLights(LightingLayer l) {
    for (final Vector2 p in layout.streetLights) {
      l.glow(p, CityLayout.tileSize * 2.3, 0.85);
    }
    final Vector2 dir = player.state.direction;
    l
      ..glow(player.position, 44, 0.5)
      ..cone(
        player.position + dir * 12,
        player.angle,
        150 + player.speed * 0.2,
        0.42,
        0.95,
      );
    for (final CarComponent car in traffic.cars) {
      final Vector2 f = Vector2(math.cos(car.angle), math.sin(car.angle));
      l
        ..cone(car.position + f * (car.size.x / 2), car.angle, 115, 0.36, 0.8)
        ..glow(car.position, 30, 0.35);
    }
    final DestinationComponent? d = _destination;
    if (d != null && !d.reached) l.glow(d.position, 100, 0.9);
    for (final CollectibleComponent c in _collectibles) {
      if (c.collected) continue;
      l.glow(c.position, c.kind == CollectibleKind.coin ? 24 : 44, 0.6);
    }
  }

  @override
  void onCoin(CollectibleComponent coin) {
    final MissionSystem? ms = missionSystem;
    if (ms == null) {
      freeRideCoins++;
    } else {
      ms.collectCoin();
    }
    _popup('+${MissionSystem.pointsPerCoin}', coin.position, GamePalette.amber);
    world.add(
      Vfx.sparks(
        at: coin.position,
        color: GamePalette.amber,
        count: 9,
        speed: 120,
        length: 5,
      ),
    );
    onEvent?.call(GameEvent.coin);
  }

  @override
  void onShard(CollectibleComponent shard) {
    missionSystem?.collectShard();
    _popup(
      'DATA SHARD +${MissionSystem.pointsShard}',
      shard.position,
      GamePalette.purple,
    );
    world
      ..add(Vfx.ring(at: shard.position, color: GamePalette.purple, radius: 70))
      ..add(
        Vfx.sparks(
          at: shard.position,
          color: GamePalette.purple,
          count: 18,
          speed: 200,
        ),
      );
    onEvent?.call(GameEvent.shard);
  }

  @override
  void onDestination(DestinationComponent destination) {
    final MissionSystem? ms = missionSystem;
    if (ms == null || !ms.reachStop(destination.stopIndex)) return;
    destination.markReached();
    _popup(
      destination.stop.kind == StopKind.pickup
          ? 'PICKED UP +${MissionSystem.pointsPerStop}'
          : 'DELIVERED +${MissionSystem.pointsPerStop}',
      destination.position,
      destination.color,
    );
    world
      ..add(Vfx.ring(at: destination.position, color: destination.color))
      ..add(
        Vfx.ring(
          at: destination.position,
          color: destination.color,
          radius: 100,
          lifespan: 0.9,
          width: 1.5,
        ),
      )
      ..add(
        Vfx.sparks(
          at: destination.position,
          color: destination.color,
          count: 20,
          speed: 220,
        ),
      );
    onEvent?.call(
      destination.stop.kind == StopKind.pickup
          ? GameEvent.pickup
          : GameEvent.deliver,
    );
    _spawnDestination();
  }

  // ---- Input / lifecycle ----------------------------------------------

  @override
  void pauseEngine() {
    input.reset();
    super.pauseEngine();
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    input.setKeys(keysPressed);
    return KeyEventResult.handled;
  }

  /// Releases the HUD notifiers. Called by the hosting screen in its own
  /// `dispose`, after the HUD widgets listening to them are gone.
  void disposeNotifiers() {
    speedKmh.dispose();
    district.dispose();
    hud.dispose();
  }
}
