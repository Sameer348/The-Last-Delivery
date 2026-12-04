import 'package:flutter/widgets.dart';

import '../app/app_services.dart';
import '../services/audio_service.dart';

/// Applies an [AudioScene] whenever the enclosing route becomes the top
/// route (pushed, or revealed again by a pop), so the music/rain mix
/// always follows what is on screen.
class SceneAudio extends StatefulWidget {
  const SceneAudio({
    super.key,
    required this.scene,
    required this.observer,
    required this.child,
  });

  final AudioScene scene;
  final RouteObserver<ModalRoute<void>> observer;
  final Widget child;

  @override
  State<SceneAudio> createState() => _SceneAudioState();
}

class _SceneAudioState extends State<SceneAudio> with RouteAware {
  ModalRoute<void>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ModalRoute<void>? route = ModalRoute.of(context);
    if (route != null && route != _route) {
      if (_route != null) widget.observer.unsubscribe(this);
      _route = route;
      widget.observer.subscribe(this, route);
    }
  }

  void _apply() => AppServices.maybeOf(context)?.audio.setScene(widget.scene);

  @override
  void didPush() => _apply();

  @override
  void didPopNext() => _apply();

  @override
  void dispose() {
    widget.observer.unsubscribe(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
