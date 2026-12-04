import 'package:flutter/material.dart';

import '../models/mission_result.dart';
import '../screens/archive_screen.dart';
import '../screens/credits_screen.dart';
import '../screens/game_over_screen.dart';
import '../screens/gameplay_screen.dart';
import '../screens/garage_screen.dart';
import '../screens/home_screen.dart';
import '../screens/mission_complete_screen.dart';
import '../screens/mission_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/splash_screen.dart';
import '../services/audio_service.dart';
import '../widgets/scene_audio.dart';

/// Arguments for [AppRoutes.gameplay]. A null mission id means Free Ride.
class GameplayArgs {
  const GameplayArgs({this.missionId});

  final String? missionId;
}

/// Arguments for the two results routes.
class ResultArgs {
  const ResultArgs({required this.result, required this.newBest});

  final MissionResult result;
  final bool newBest;
}

/// Named routes for the whole app.
abstract final class AppRoutes {
  static const String splash = '/';
  static const String home = '/home';
  static const String missions = '/missions';
  static const String garage = '/garage';
  static const String settings = '/settings';
  static const String credits = '/credits';
  static const String archive = '/archive';
  static const String gameplay = '/gameplay';
  static const String missionComplete = '/mission-complete';
  static const String gameOver = '/game-over';

  /// Lets screens react to becoming visible again (audio scenes).
  static final RouteObserver<ModalRoute<void>> observer =
      RouteObserver<ModalRoute<void>>();

  /// Music/rain mix per route.
  static AudioScene sceneFor(String? name) => switch (name) {
    gameplay => AudioScene.ride,
    missionComplete || gameOver => AudioScene.results,
    _ => AudioScene.menu,
  };

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final Object? args = settings.arguments;
    final Widget page = switch (settings.name) {
      splash => const SplashScreen(),
      home => const HomeScreen(),
      missions => const MissionScreen(),
      garage => const GarageScreen(),
      AppRoutes.settings => const SettingsScreen(),
      credits => const CreditsScreen(),
      archive => const ArchiveScreen(),
      gameplay => GameplayScreen(
        missionId: args is GameplayArgs ? args.missionId : null,
      ),
      missionComplete when args is ResultArgs => MissionCompleteScreen(
        args: args,
      ),
      gameOver when args is ResultArgs => GameOverScreen(args: args),
      _ => const HomeScreen(),
    };
    // Splash -> Home uses a slow cross-fade; everything else a quick
    // fade + rise so screens feel like holographic panels sliding in.
    return NeonPageRoute<dynamic>(
      settings: settings,
      builder: (_) => SceneAudio(
        scene: sceneFor(settings.name),
        observer: observer,
        child: page,
      ),
      slow: settings.name == home,
    );
  }
}

class NeonPageRoute<T> extends PageRouteBuilder<T> {
  NeonPageRoute({
    required WidgetBuilder builder,
    super.settings,
    bool slow = false,
  }) : super(
         transitionDuration: Duration(milliseconds: slow ? 700 : 340),
         reverseTransitionDuration: const Duration(milliseconds: 260),
         pageBuilder: (BuildContext context, _, _) => builder(context),
         transitionsBuilder:
             (
               BuildContext context,
               Animation<double> animation,
               Animation<double> secondary,
               Widget child,
             ) {
               final Animation<double> curved = CurvedAnimation(
                 parent: animation,
                 curve: Curves.easeOutCubic,
                 reverseCurve: Curves.easeInCubic,
               );
               return FadeTransition(
                 opacity: curved,
                 child: SlideTransition(
                   position: Tween<Offset>(
                     begin: Offset(0, slow ? 0 : 0.035),
                     end: Offset.zero,
                   ).animate(curved),
                   child: child,
                 ),
               );
             },
       );
}
