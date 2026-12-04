import 'dart:async';

import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/material.dart';

import '../app/app_services.dart';
import '../app/routes.dart';
import '../app/theme.dart';
import '../game/components/bicycle.dart';
import '../game/game_event.dart';
import '../game/hud_state.dart';
import '../game/last_delivery_game.dart';
import '../models/mission.dart';
import '../models/mission_result.dart';
import '../models/player_progress.dart';
import '../services/audio_service.dart';
import '../services/haptics.dart';
import '../services/storage_service.dart';
import '../widgets/custom_joystick.dart';
import '../widgets/fx_widgets.dart';
import '../widgets/game_card.dart';
import '../widgets/game_hud.dart';
import '../widgets/mission_briefing.dart';
import '../widgets/mission_hud.dart';
import '../widgets/neon_button.dart';
import '../widgets/neon_text.dart';
import 'pause_screen.dart';

enum _Phase { briefing, countdown, playing, ended }

/// Hosts the Flame game with the Flutter HUD, joystick, briefing, countdown
/// and pause menu on top.
///
/// Lifecycle: whenever the app stops being active during play (call,
/// Control Center, home gesture), the engine pauses and the pause menu
/// appears; the mission timer only advances while the engine runs.
class GameplayScreen extends StatefulWidget {
  const GameplayScreen({super.key, this.missionId});

  /// Null for Free Ride.
  final String? missionId;

  @override
  State<GameplayScreen> createState() => _GameplayScreenState();
}

class _GameplayScreenState extends State<GameplayScreen>
    with WidgetsBindingObserver {
  LastDeliveryGame? _game;
  Mission? _mission;
  late StorageService _storage;
  late AudioService _audio;
  final FlashController _flash = FlashController();

  /// Last whole second announced by the low-time warning beep.
  int? _warnedSecond;

  _Phase _phase = _Phase.briefing;
  bool _paused = false;

  /// 3..1 during countdown, 0 shows "GO!", -1 hides the overlay.
  int _count = -1;
  Timer? _countdown;
  MissionResult? _ended;
  bool _leaving = false;

  static const double _missionHudHeight = 176;
  static const double _freeRideHudHeight = 96;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_game != null) return;
    final AppServices services = AppServices.of(context);
    _storage = services.storage;
    _audio = services.audio;
    final PlayerProgress progress = _storage.progress.value;
    _mission = MissionCatalog.byId(widget.missionId);
    _phase = _mission == null ? _Phase.playing : _Phase.briefing;
    _game =
        LastDeliveryGame(
            mission: _mission,
            bike: BikeStats.byId(progress.selectedBikeId),
            spawnShard:
                _mission == null ||
                !progress.collectedShards.contains(_mission!.shardId),
          )
          ..reduceMotion = _storage.settings.value.reduceMotion
          ..onEvent = _onGameEvent
          ..onMissionEnded = _onMissionEnded;
    _game!.hud.addListener(_checkLowTime);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) return;
    if (_phase == _Phase.countdown) _cancelCountdown();
    if (_phase == _Phase.playing) _pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdown?.cancel();
    _game?.hud.removeListener(_checkLowTime);
    _game?.disposeNotifiers();
    _flash.dispose();
    super.dispose();
  }

  // ---- Flow -------------------------------------------------------------

  /// Sound, haptics and screen flashes for what happens in the game.
  void _onGameEvent(GameEvent event) {
    switch (event) {
      case GameEvent.coin:
        _audio.play(Sfx.coin);
        Haptics.selection();
      case GameEvent.shard:
        _audio.play(Sfx.shard);
        Haptics.medium();
        _flashEdges(AppColors.purple, strength: 0.7);
      case GameEvent.pickup:
        _audio.play(Sfx.pickup);
        Haptics.medium();
        _flashEdges(AppColors.amber, strength: 0.5);
      case GameEvent.deliver:
        _audio.play(Sfx.deliver);
        Haptics.medium();
        _flashEdges(AppColors.cyan, strength: 0.6);
      case GameEvent.crash:
        _audio.play(Sfx.crash);
        Haptics.heavy();
        _flashEdges(
          AppColors.danger,
          duration: const Duration(milliseconds: 650),
        );
      case GameEvent.bump:
        _audio.play(Sfx.bump);
        Haptics.light();
      case GameEvent.hardBump:
        _audio.play(Sfx.bump);
        Haptics.medium();
      case GameEvent.lightning:
        break; // Drawn by the game's lighting layer.
      case GameEvent.thunder:
        _audio.play(Sfx.thunder);
    }
  }

  /// Coloured screen-edge flash, unless Reduce Motion is on.
  void _flashEdges(
    Color color, {
    double strength = 1,
    Duration duration = const Duration(milliseconds: 450),
  }) {
    if (_storage.settings.value.reduceMotion) return;
    _flash.flash(color, strength: strength, duration: duration);
  }

  /// Beeps once per second during the last 10 seconds of a mission.
  void _checkLowTime() {
    final double? left = _game?.hud.value.timeLeft;
    if (left == null || _phase != _Phase.playing || _paused) return;
    final int second = left.ceil();
    if (second > 10 || second <= 0 || second == _warnedSecond) return;
    _warnedSecond = second;
    _audio.play(Sfx.warning);
  }

  void _startCountdown() {
    Haptics.selection();
    _audio.play(Sfx.tick);
    setState(() {
      _phase = _Phase.countdown;
      _count = 3;
    });
    _countdown = Timer.periodic(const Duration(milliseconds: 800), (Timer t) {
      if (!mounted) return t.cancel();
      if (_count > 1) {
        Haptics.selection();
        _audio.play(Sfx.tick);
        setState(() => _count--);
      } else {
        t.cancel();
        Haptics.medium();
        _audio.play(Sfx.go);
        _game?.startMission();
        setState(() {
          _count = 0; // "GO!"
          _phase = _Phase.playing;
        });
        _countdown = Timer(const Duration(milliseconds: 600), () {
          if (mounted && _count == 0) setState(() => _count = -1);
        });
      }
    });
  }

  void _cancelCountdown() {
    _countdown?.cancel();
    setState(() {
      _phase = _Phase.briefing;
      _count = -1;
    });
  }

  void _pause() {
    final LastDeliveryGame? game = _game;
    if (game == null || _paused || !mounted || _phase == _Phase.ended) return;
    game.pauseEngine();
    setState(() => _paused = true);
  }

  void _resume() {
    _game?.resumeEngine();
    setState(() => _paused = false);
  }

  Future<void> _bankFreeRideCoins() async {
    final LastDeliveryGame? game = _game;
    if (_mission == null && game != null && game.freeRideCoins > 0) {
      final int coins = game.freeRideCoins;
      game.freeRideCoins = 0;
      await _storage.bankCoins(coins);
    }
  }

  Future<void> _restart() async {
    if (_leaving) return;
    _leaving = true;
    await _bankFreeRideCoins();
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(
      AppRoutes.gameplay,
      arguments: GameplayArgs(missionId: widget.missionId),
    );
  }

  Future<void> _quit() async {
    if (_leaving) return;
    _leaving = true;
    await _bankFreeRideCoins();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _onMissionEnded(MissionResult result) async {
    final Mission? m = _mission;
    if (m == null || !mounted) return;
    setState(() {
      _phase = _Phase.ended;
      _ended = result;
    });
    if (result.success) {
      Haptics.heavy();
      _audio.play(Sfx.complete);
    } else {
      Haptics.vibrate();
      _audio.play(Sfx.fail);
    }
    // Save first, so progress is never lost even if the app is closed
    // during the end banner.
    final bool newBest = await _storage.recordMissionResult(
      result,
      missionIndex: m.index,
      missionCount: MissionCatalog.all.length,
    );
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (!mounted || _leaving) return;
    _leaving = true;
    Navigator.of(context).pushReplacementNamed(
      result.success ? AppRoutes.missionComplete : AppRoutes.gameOver,
      arguments: ResultArgs(result: result, newBest: newBest),
    );
  }

  // ---- UI ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final LastDeliveryGame game = _game!;
    final Mission? mission = _mission;
    final EdgeInsets safe = MediaQuery.paddingOf(context);
    final double hudHeight = mission == null
        ? _freeRideHudHeight
        : _missionHudHeight;
    game.setHudInsets(top: safe.top + hudHeight, bottom: safe.bottom);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (didPop) return;
        if (_phase == _Phase.briefing) {
          _quit();
        } else if (_phase == _Phase.playing) {
          _paused ? _resume() : _pause();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.night,
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            GameWidget<LastDeliveryGame>(
              game: game,
              autofocus: true,
              loadingBuilder: (_) => const ColoredBox(color: AppColors.night),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              top: MediaQuery.sizeOf(context).height * 0.38,
              child: SafeArea(
                top: false,
                child: CustomJoystick(
                  input: game.input,
                  radius: 58 * _storage.settings.value.joystickSize.scale,
                  enabled: _phase == _Phase.playing && !_paused,
                ),
              ),
            ),
            if (_phase != _Phase.briefing)
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: mission == null
                      ? _freeRideHud(game)
                      : _missionHud(game),
                ),
              ),
            ScreenFlash(controller: _flash),
            if (_phase == _Phase.briefing && mission != null)
              MissionBriefing(
                mission: mission,
                bestStars:
                    _storage.progress.value.missionStars[mission.id] ?? 0,
                onStart: _startCountdown,
                onBack: _quit,
              ),
            if (_count >= 0)
              IgnorePointer(child: _CountdownOverlay(count: _count)),
            if (_ended != null)
              IgnorePointer(child: _EndBanner(result: _ended!)),
            if (_paused)
              PauseOverlay(
                onResume: _resume,
                onRestart: _restart,
                onQuit: _quit,
              ),
          ],
        ),
      ),
    );
  }

  Widget _pauseButton() => NeonIconButton(
    icon: Icons.pause_rounded,
    semanticLabel: 'Pause',
    onPressed: _pause,
  );

  Widget _freeRideHud(LastDeliveryGame game) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _pauseButton(),
            const SizedBox(width: 12),
            Expanded(
              child: Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.only(top: 4, right: 12),
                  child: DistrictBadge(district: game.district),
                ),
              ),
            ),
            Speedometer(speed: game.speedKmh),
          ],
        ),
        ValueListenableBuilder<HudState>(
          valueListenable: game.hud,
          builder: (BuildContext context, HudState hud, _) => PopOnChange(
            value: hud.coins,
            child: StatChip(icon: Icons.toll_rounded, value: '${hud.coins}'),
          ),
        ),
      ],
    );
  }

  Widget _missionHud(LastDeliveryGame game) {
    return ValueListenableBuilder<HudState>(
      valueListenable: game.hud,
      builder: (BuildContext context, HudState hud, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _pauseButton(),
                Expanded(
                  child: Center(
                    child: MissionTimer(
                      timeLeft: hud.timeLeft ?? 0,
                      timeLimit: hud.timeLimit ?? 1,
                    ),
                  ),
                ),
                Speedometer(speed: game.speedKmh),
              ],
            ),
            const SizedBox(height: 6),
            // New objective slides in when a stop is completed.
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 380),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (Widget child, Animation<double> a) =>
                  FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.25, 0),
                        end: Offset.zero,
                      ).animate(a),
                      child: child,
                    ),
                  ),
              layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
                alignment: Alignment.topCenter,
                children: <Widget>[...previous, ?current],
              ),
              child: ObjectiveCard(key: ValueKey<int>(hud.stopIndex), hud: hud),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                PopOnChange(
                  value: hud.score,
                  scale: 1.12,
                  child: StatChip(
                    icon: Icons.bolt_rounded,
                    value: '${hud.score}',
                    accent: AppColors.cyan,
                  ),
                ),
                const SizedBox(width: 8),
                PopOnChange(
                  value: hud.coins,
                  child: StatChip(
                    icon: Icons.toll_rounded,
                    value: '${hud.coins}',
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(child: IntegrityBar(integrity: hud.integrity)),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _CountdownOverlay extends StatelessWidget {
  const _CountdownOverlay({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        transitionBuilder: (Widget child, Animation<double> a) =>
            ScaleTransition(
              scale: Tween<double>(
                begin: 1.8,
                end: 1,
              ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
              child: FadeTransition(opacity: a, child: child),
            ),
        child: FlickerText(
          count == 0 ? 'GO!' : '$count',
          key: ValueKey<int>(count),
          flicker: false,
          color: count == 0 ? AppColors.magenta : AppColors.cyan,
          style: AppText.hero.copyWith(fontSize: 96),
        ),
      ),
    );
  }
}

class _EndBanner extends StatelessWidget {
  const _EndBanner({required this.result});

  final MissionResult result;

  @override
  Widget build(BuildContext context) {
    final (String title, Color color) = result.success
        ? ('DELIVERED', AppColors.cyan)
        : result.failReason == FailReason.packageDestroyed
        ? ('PACKAGE LOST', AppColors.danger)
        : ("TIME'S UP", AppColors.magenta);
    return ColoredBox(
      color: AppColors.night.withValues(alpha: 0.45),
      child: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: 1),
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutBack,
          builder: (BuildContext context, double t, Widget? child) =>
              Transform.scale(
                scale: 0.6 + 0.4 * t,
                child: Opacity(opacity: t.clamp(0.0, 1.0), child: child),
              ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: FlickerText(
                title,
                color: color,
                style: AppText.hero.copyWith(fontSize: 54),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
