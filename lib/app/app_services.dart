import 'package:flutter/widgets.dart';

import '../services/audio_service.dart';
import '../services/storage_service.dart';

/// Lightweight dependency scope: exposes app-wide services to the widget
/// tree without adding a state-management package.
class AppServices extends InheritedWidget {
  const AppServices({
    super.key,
    required this.storage,
    required this.audio,
    required super.child,
  });

  final StorageService storage;
  final AudioService audio;

  static AppServices of(BuildContext context) {
    final AppServices? scope = maybeOf(context);
    assert(scope != null, 'AppServices not found in the widget tree');
    return scope!;
  }

  /// For reusable widgets that may be built outside the app (tests).
  static AppServices? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppServices>();

  @override
  bool updateShouldNotify(AppServices oldWidget) =>
      storage != oldWidget.storage || audio != oldWidget.audio;
}
